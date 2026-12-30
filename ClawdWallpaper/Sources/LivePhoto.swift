import AVFoundation
import CoreGraphics
import ImageIO
import Photos
import UniformTypeIdentifiers
import VideoToolbox

/// Makes the iPhone wallpapers: a still and a short movie that share an ID, which is what a Live Photo is.
///
/// Any such pair plays in Photos. The Lock Screen is pickier and undocumented, and says "Motion not available" unless
/// the movie also has a `live-photo-info` track, runs at 60 fps and has a frame that matches the still.
/// Those findings, and the track's setup and sample bytes, come from https://github.com/pudding0503/live-photo-batch
/// (MIT License, copyright its authors; see THIRD-PARTY.md).
enum LivePhoto {
    static let scale = 4, grid = (w: 215, h: 466) // 860 x 1864: the Lock Screen may refuse anything taller than 1920
    static let fps = 60
    typealias Files = (photo: URL, movie: URL)
    struct Failure: LocalizedError { let errorDescription: String? }

    /// Where the still sits in the movie.
    enum Style {
        case loop    // holds the final pose, fades to the start, plays, and lands on the final pose again
        case ending  // plays once; the still is the last frame
        case opening // holds the first frame, then plays; the still is the first frame
        /// 0.8 seconds with the still at 0.5. The Lock Screen is reported to play only the half second before the still,
        /// slowed down, and to prefer short clips. Shows the given part of the act, then rests on the still.
        case short(from: Double, to: Double)
    }

    /// The part of each act to show, in seconds from its start. Each ends on a good still.
    static func clip(_ act: Scene.Act) -> (name: String, from: Double, to: Double) {
        switch act {
        case .butterfly: ("Butterfly", 2.4, 5.7)
        case .ball: ("Ball", 0.6, 4.25)
        case .bug: ("Bug", 1.2, 5.2)
        case .star: ("Star", 0.5, 3.5)
        case .saucer: ("UFO", 1.9, 5.5)
        case .rain: ("Rain", 2.8, 5.8)
        case .ghost: ("Ghost", 2.2, 6.3)
        case .balloon: ("Balloon", 2.1, 5.3)
        case .coffee: ("Coffee", 1.1, 4.1)
        case .disco: ("Disco", 2.4, 5.7)
        case .cat: ("Cat", 2.2, 5.8)
        case .rocket: ("Rocket", 3.3, 6.2)
        case .snow: ("Snow", 2.4, 5.6)
        case .bubbles: ("Bubbles", 2.2, 5)
        case .flower: ("Flower", 3.8, 6.9)
        case .gift: ("Present", 3.1, 6.2)
        case .fireworks: ("Fireworks", 5, 7.9)
        case .skate: ("Skateboard", 1.8, 4.85)
        case .cake: ("Cake", 3.4, 6.45)
        case .night: ("Moon", 1.6, 5.6)
        }
    }

    static func exportAll(to folder: URL) async throws -> [Files] {
        try await export(Scene.Act.allCases.map { ($0, .loop) }, to: folder)
    }
    static func export(_ list: [(Scene.Act, Style)], to folder: URL) async throws -> [Files] {
        try await withThrowingTaskGroup(of: Files.self) { group in
            for (act, style) in list { group.addTask { try await export(act, style, to: folder) } }
            var all: [Files] = []
            for try await files in group { all.append(files) }
            return all.sorted { $0.photo.path < $1.photo.path }
        }
    }

    private static func context(_ data: UnsafeMutableRawPointer?, _ bytesPerRow: Int) -> CGContext {
        let c = CGContext(data: data, width: grid.w * scale, height: grid.h * scale, bitsPerComponent: 8, bytesPerRow: bytesPerRow, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                          bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
        c.interpolationQuality = .none
        return c
    }

    static func export(_ act: Scene.Act, _ style: Style, to folder: URL) async throws -> Files {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var clip = clip(act), frames = 156, stillFrame = 30, hold = 33, fade = 0, loops = false
        switch style {
        case .loop: fade = 12; loops = true
        case .ending: hold = 0; stillFrame = frames - 1
        case .opening: break
        case .short(let from, let to): (clip.from, clip.to) = (from, to); frames = 48; hold = 0
        }
        let end = frames == 48 ? stillFrame : frames - 1
        let photo = folder.appendingPathComponent("Clawd \(clip.name).heic"), movie = folder.appendingPathComponent("Clawd \(clip.name).mov")
        for url in [photo, movie] { try? FileManager.default.removeItem(at: url) } // our own earlier export
        let id = UUID().uuidString, scene = Scene(width: grid.w, height: grid.h), W = grid.w * scale, H = grid.h * scale
        let first = Scene.start(of: act) + clip.from, last = Scene.start(of: act) + clip.to

        func paint(_ i: Int, into c: CGContext) {
            let box = CGRect(x: 0, y: 0, width: W, height: H)
            let q = min(1, Double(max(0, i - hold - fade)) / Double(end - hold - fade))
            if loops, i < hold { c.draw(scene.render(last), in: box); return }
            c.draw(scene.render(first + (last - first) * q), in: box)
            if loops, i < hold + fade {
                c.setAlpha(1 - CGFloat(i - hold + 1) / CGFloat(fade + 1))
                c.draw(scene.render(last), in: box)
                c.setAlpha(1)
            }
        }

        let still = context(nil, 0)
        paint(stillFrame, into: still)
        guard let dest = CGImageDestinationCreateWithURL(photo as CFURL, UTType.heic.identifier as CFString, 1, nil) else { throw Failure(errorDescription: "Couldn't create the still image.") }
        CGImageDestinationAddImage(dest, still.makeImage()!, [kCGImagePropertyMakerAppleDictionary: ["17": id], kCGImageDestinationLossyCompressionQuality: 0.95] as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { throw Failure(errorDescription: "Couldn't save the still image.") }

        let writer = try AVAssetWriter(outputURL: movie, fileType: .mov)
        writer.movieTimeScale = 600
        let idItem = AVMutableMetadataItem()
        idItem.identifier = .quickTimeMetadataContentIdentifier
        idItem.dataType = kCMMetadataBaseDataType_UTF8 as String
        idItem.value = id as NSString
        writer.metadata = [idItem]

        let video = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.hevc, AVVideoWidthKey: W, AVVideoHeightKey: H,
            AVVideoColorPropertiesKey: [AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2, AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2, AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2],
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 12_000_000, AVVideoExpectedSourceFrameRateKey: fps, AVVideoAllowFrameReorderingKey: false,
                                              AVVideoProfileLevelKey: kVTProfileLevel_HEVC_Main_AutoLevel as String],
        ])
        video.mediaTimeScale = 600
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: video, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: W, kCVPixelBufferHeightKey as String: H,
        ])

        // Marks which moment of the movie the still belongs to.
        let timeKey = "mdta/com.apple.quicktime.still-image-time", transformKey = "mdta/com.apple.quicktime.live-photo-still-image-transform"
        let marker = try metadataInput([(timeKey, kCMMetadataBaseDataType_SInt8 as String, nil), (transformKey, kCMMetadataBaseDataType_PerspectiveTransformF64 as String, nil)], 600)
        // What the iPhone camera records with every frame. The Lock Screen looks for it.
        CMMetadataDataTypeRegistryRegisterDataType(infoType as CFString, description: "Live Photo info" as CFString, conformingDataTypes: [kCMMetadataBaseDataType_RawData] as CFArray)
        let info = try metadataInput([(infoKey, infoType, infoSetup)], 60000)
        let markerAdaptor = AVAssetWriterInputMetadataAdaptor(assetWriterInput: marker), infoAdaptor = AVAssetWriterInputMetadataAdaptor(assetWriterInput: info)
        for input in [video, info, marker] { input.expectsMediaDataInRealTime = false; writer.add(input) }
        for input in [info, marker] { input.addTrackAssociation(withTrackOf: video, type: AVAssetTrack.AssociationType.metadataReferent.rawValue) }

        guard writer.startWriting() else { throw writer.error ?? Failure(errorDescription: "Couldn't start the movie.") }
        writer.startSession(atSourceTime: .zero)
        func time(_ i: Int) -> CMTime { CMTime(value: Int64(i * 600 / fps), timescale: 600) }
        func ready(_ input: AVAssetWriterInput) async throws {
            while !input.isReadyForMoreMediaData {
                if writer.status == .failed { throw writer.error ?? Failure(errorDescription: "The movie stopped early.") }
                try await Task.sleep(nanoseconds: 2_000_000)
            }
        }
        let identity: [NSNumber] = [1, 0, 0, 0, 1, 0, 0, 0, 1]
        try await ready(marker)
        guard markerAdaptor.append(AVTimedMetadataGroup(items: [item(timeKey, kCMMetadataBaseDataType_SInt8 as String, -1 as NSNumber), item(transformKey, kCMMetadataBaseDataType_PerspectiveTransformF64 as String, identity as NSArray)],
                                                        timeRange: CMTimeRange(start: time(stillFrame), duration: CMTime(value: 1, timescale: 600)))) else { throw writer.error ?? Failure(errorDescription: "Couldn't mark the still.") }
        marker.markAsFinished()

        for i in 0..<frames {
            try await ready(info)
            guard infoAdaptor.append(AVTimedMetadataGroup(items: [item(infoKey, infoType, infoSample as NSData)], timeRange: CMTimeRange(start: time(i), end: time(i + 1)))) else { throw writer.error ?? Failure(errorDescription: "Couldn't write the Live Photo info.") }
            try await ready(video)
            var buffer: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &buffer)
            guard let buffer else { throw Failure(errorDescription: "Ran out of memory for the movie.") }
            CVPixelBufferLockBaseAddress(buffer, [])
            paint(i, into: context(CVPixelBufferGetBaseAddress(buffer), CVPixelBufferGetBytesPerRow(buffer)))
            CVPixelBufferUnlockBaseAddress(buffer, [])
            guard adaptor.append(buffer, withPresentationTime: time(i)) else { throw writer.error ?? Failure(errorDescription: "Couldn't write a frame.") }
        }
        info.markAsFinished()
        video.markAsFinished()
        writer.endSession(atSourceTime: time(frames))
        await writer.finishWriting()
        guard writer.status == .completed else { throw writer.error ?? Failure(errorDescription: "Couldn't finish the movie.") }
        return (photo, movie)
    }

    private static func metadataInput(_ keys: [(id: String, type: String, setup: Data?)], _ timescale: CMTimeScale) throws -> AVAssetWriterInput {
        let specs = keys.map { key -> [CFString: Any] in
            var spec: [CFString: Any] = [kCMMetadataFormatDescriptionMetadataSpecificationKey_Identifier: key.id, kCMMetadataFormatDescriptionMetadataSpecificationKey_DataType: key.type]
            if let setup = key.setup { spec[kCMMetadataFormatDescriptionMetadataSpecificationKey_SetupData] = setup }
            return spec
        }
        var desc: CMFormatDescription?
        let result = CMMetadataFormatDescriptionCreateWithMetadataSpecifications(allocator: nil, metadataType: kCMMetadataFormatType_Boxed, metadataSpecifications: specs as CFArray, formatDescriptionOut: &desc)
        guard let desc else { throw Failure(errorDescription: "Couldn't describe the metadata (\(result)).") }
        let input = AVAssetWriterInput(mediaType: .metadata, outputSettings: nil, sourceFormatHint: desc)
        input.mediaTimeScale = timescale
        return input
    }
    private static func item(_ id: String, _ type: String, _ value: any NSCopying & NSObjectProtocol) -> AVMetadataItem {
        let it = AVMutableMetadataItem()
        it.identifier = AVMetadataIdentifier(rawValue: id); it.dataType = type; it.value = value
        return it
    }

    private static let infoKey = "mdta/com.apple.quicktime.live-photo-info", infoType = "com.apple.quicktime.com.apple.quicktime.live-photo-info"
    private static let infoSetup = Data(base64Encoded: "AAABWWNmZ3ZicGxpc3QwMNMBAgMEBQxfECFMaXZlUGhvdG9NZXRhZGF0YVNldHVwRGF0YVZlcnNpb25dU3lzdGVtVmVyc2lvbl8QEUZyYW1ld29ya1ZlcnNpb25zEAHTBgcICQoLXxATUHJvZHVjdEJ1aWxkVmVyc2lvbltQcm9kdWN0TmFtZV5Qcm9kdWN0VmVyc2lvblgyMUE1Mjc3aFlpUGhvbmUgT1NUMTcuMNQNDg8QERITFFpDb3JlTW90aW9uXUNNQ2FwdHVyZUNvcmVeSDEwSVNQU2VydmljZXNZQ29yZU1lZGlhWDI4NjguMC4yVzQ0Ni41LjNUMjAuMl4zMDQ1LjY5LjIuMTEuNAAIAA8AMwBBAFUAVwBeAHQAgACPAJgAogCnALAAuwDJANgA4gDrAPMA+AAAAAAAAAIBAAAAAAAAABUAAAAAAAAAAAAAAAAAAAEHAAAAEGRpbXMAAAeAAAAFoA==")!
    private static let infoSample = Data(base64Encoded: "AwAAAL3DbTzjtettgAAAAHuArUJaLWRBCgjLPn/upr156fY/AACAQAQA/wAAAAAAAAAAAAAAAAAAAAAAAAAAAAcAAABSXoc+5m5SvxsqasTTeGK/dh7SPd4/jsMT9S85svBEOf8wnb8aF/HtGwcAACBnlu0bBwAAAAAAAAAAAAAAAAAAAAAAAA==")!

    static func addToPhotos(_ all: [Files]) async throws {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { throw Failure(errorDescription: "Photos access is off. Turn it on in System Settings > Privacy & Security > Photos.") }
        try await PHPhotoLibrary.shared().performChanges {
            for files in all {
                let request = PHAssetCreationRequest.forAsset()
                request.addResource(with: .photo, fileURL: files.photo, options: nil)
                request.addResource(with: .pairedVideo, fileURL: files.movie, options: nil)
            }
        }
    }

    /// Asks the system whether it accepts the pair as one Live Photo.
    static func isValid(_ files: (photo: URL, movie: URL)) async -> Bool {
        await withCheckedContinuation { done in
            var answered = false
            PHLivePhoto.request(withResourceFileURLs: [files.photo, files.movie], placeholderImage: nil, targetSize: .zero, contentMode: .aspectFit) { live, info in
                if !answered, (info[PHLivePhotoInfoIsDegradedKey] as? Bool) != true { answered = true; done.resume(returning: live != nil) }
            }
        }
    }
}
