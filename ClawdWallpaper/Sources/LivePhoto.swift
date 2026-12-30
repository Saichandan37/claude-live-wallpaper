import AVFoundation
import CoreGraphics
import ImageIO
import Photos
import UniformTypeIdentifiers

/// Makes the iPhone wallpapers, one per act: a still and a short movie that share an ID, which is what a Live Photo is.
enum LivePhoto {
    static let scale = 6, grid = (w: 215, h: 466) // 1290 x 2796
    static let seconds = 3.0, fps = 30
    typealias Files = (photo: URL, movie: URL)

    /// The part of each act to show, in seconds from its start. Each ends on a good still, and longer parts play a little faster.
    static func clip(_ act: Scene.Act) -> (name: String, from: Double, to: Double) {
        switch act {
        case .butterfly: ("Butterfly", 2.4, 5.7)
        case .ball: ("Ball", 0.6, 4.25)
        case .bug: ("Bug", 1.2, 5.2)
        case .star: ("Star", 0.5, 3.5)
        case .saucer: ("UFO", 1.9, 5.5)
        case .rain: ("Rain", 2.8, 5.8)
        }
    }
    static func exportAll(to folder: URL) async throws -> [Files] {
        try await withThrowingTaskGroup(of: Files.self) { group in
            for act in Scene.Act.allCases { group.addTask { try await export(act, to: folder) } }
            var all: [Files] = []
            for try await files in group { all.append(files) }
            return all.sorted { $0.photo.path < $1.photo.path }
        }
    }

    struct Failure: LocalizedError { let errorDescription: String? }

    static func draw(_ scene: Scene, _ t: Double, into ctx: CGContext) {
        ctx.interpolationQuality = .none
        ctx.draw(scene.render(t), in: CGRect(x: 0, y: 0, width: ctx.width, height: ctx.height))
    }

    static func export(_ act: Scene.Act, to folder: URL) async throws -> (photo: URL, movie: URL) {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let clip = clip(act), photo = folder.appendingPathComponent("Clawd \(clip.name).heic"), movie = folder.appendingPathComponent("Clawd \(clip.name).mov")
        for url in [photo, movie] { try? FileManager.default.removeItem(at: url) } // our own earlier export
        let id = UUID().uuidString, scene = Scene(width: grid.w, height: grid.h)
        let W = grid.w * scale, H = grid.h * scale, frames = Int(seconds * Double(fps))
        func moment(_ i: Int) -> Double { Scene.start(of: act) + clip.from + (clip.to - clip.from) * Double(i) / Double(frames - 1) }

        // Still: the last frame, so the motion settles into it.
        let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
        draw(scene, moment(frames - 1), into: ctx)
        guard let dest = CGImageDestinationCreateWithURL(photo as CFURL, UTType.heic.identifier as CFString, 1, nil) else { throw Failure(errorDescription: "Couldn't create the still image.") }
        CGImageDestinationAddImage(dest, ctx.makeImage()!, [kCGImagePropertyMakerAppleDictionary: ["17": id], kCGImageDestinationLossyCompressionQuality: 0.95] as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { throw Failure(errorDescription: "Couldn't save the still image.") }

        let writer = try AVAssetWriter(outputURL: movie, fileType: .mov)
        let idItem = AVMutableMetadataItem()
        idItem.identifier = .quickTimeMetadataContentIdentifier
        idItem.dataType = kCMMetadataBaseDataType_UTF8 as String
        idItem.value = id as NSString
        writer.metadata = [idItem]

        let video = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.hevc, AVVideoWidthKey: W, AVVideoHeightKey: H,
            AVVideoColorPropertiesKey: [AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2, AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2, AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2],
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 16_000_000],
        ])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: video, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: W, kCVPixelBufferHeightKey as String: H,
        ])
        // Marks which moment of the movie the still belongs to.
        let key = "mdta/com.apple.quicktime.still-image-time"
        var desc: CMFormatDescription?
        CMMetadataFormatDescriptionCreateWithMetadataSpecifications(allocator: nil, metadataType: kCMMetadataFormatType_Boxed, metadataSpecifications: [[
            kCMMetadataFormatDescriptionMetadataSpecificationKey_Identifier: key,
            kCMMetadataFormatDescriptionMetadataSpecificationKey_DataType: kCMMetadataBaseDataType_SInt8,
        ]] as CFArray, formatDescriptionOut: &desc)
        let marker = AVAssetWriterInput(mediaType: .metadata, outputSettings: nil, sourceFormatHint: desc)
        let markerAdaptor = AVAssetWriterInputMetadataAdaptor(assetWriterInput: marker)
        writer.add(video); writer.add(marker)
        guard writer.startWriting() else { throw writer.error ?? Failure(errorDescription: "Couldn't start the movie.") }
        writer.startSession(atSourceTime: .zero)

        let stillItem = AVMutableMetadataItem()
        stillItem.identifier = AVMetadataIdentifier(rawValue: key)
        stillItem.dataType = kCMMetadataBaseDataType_SInt8 as String
        stillItem.value = -1 as NSNumber
        let one = CMTime(value: 1, timescale: CMTimeScale(fps))
        markerAdaptor.append(AVTimedMetadataGroup(items: [stillItem], timeRange: CMTimeRange(start: CMTime(value: Int64(frames - 1), timescale: CMTimeScale(fps)), duration: one)))
        marker.markAsFinished()

        for i in 0..<frames {
            while !video.isReadyForMoreMediaData {
                if writer.status == .failed { throw writer.error ?? Failure(errorDescription: "The movie stopped early.") }
                try await Task.sleep(nanoseconds: 5_000_000)
            }
            var buffer: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &buffer)
            guard let buffer else { throw Failure(errorDescription: "Ran out of memory for the movie.") }
            CVPixelBufferLockBaseAddress(buffer, [])
            let c = CGContext(data: CVPixelBufferGetBaseAddress(buffer), width: W, height: H, bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
                              space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
            draw(scene, moment(i), into: c)
            CVPixelBufferUnlockBaseAddress(buffer, [])
            guard adaptor.append(buffer, withPresentationTime: CMTime(value: Int64(i), timescale: CMTimeScale(fps))) else { throw writer.error ?? Failure(errorDescription: "Couldn't write a frame.") }
        }
        video.markAsFinished()
        await writer.finishWriting()
        guard writer.status == .completed else { throw writer.error ?? Failure(errorDescription: "Couldn't finish the movie.") }
        return (photo, movie)
    }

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
