import AppKit
import ImageIO
import UniformTypeIdentifiers

enum TaskImageCodec {
    private static let sizeLimit = 32 * 1024 * 1024

    static func read(from url: URL) throws -> PendingTaskImage {
        let hasAccess = url.startAccessingSecurityScopedResource()
        defer { if hasAccess { url.stopAccessingSecurityScopedResource() } }
        let values = try url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
        guard values.isRegularFile == true else { throw ImageError.unreadable }
        guard (values.fileSize ?? 0) <= sizeLimit else { throw ImageError.tooLarge }
        let data = try Data(contentsOf: url, options: .mappedIfSafe)
        return try read(data: data, name: url.lastPathComponent)
    }

    static func read(data: Data, name: String) throws -> PendingTaskImage {
        guard data.count <= sizeLimit else { throw ImageError.tooLarge }
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = thumbnail(source, maxPixel: 2400) else { throw ImageError.unreadable }
        let png = NSMutableData()
        guard let encoder = CGImageDestinationCreateWithData(png, UTType.png.identifier as CFString, 1, nil) else {
            throw ImageError.unreadable
        }
        CGImageDestinationAddImage(encoder, image, nil)
        guard CGImageDestinationFinalize(encoder) else { throw ImageError.unreadable }
        let attachment = TaskAttachment(id: UUID(), name: name.isEmpty ? "Image" : name)
        return PendingTaskImage(attachment: attachment, data: Data(referencing: png))
    }

    static func preview(at url: URL, maxPixel: Int) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return thumbnail(source, maxPixel: maxPixel)
    }

    private static func thumbnail(_ source: CGImageSource, maxPixel: Int) -> CGImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
            kCGImageSourceShouldCacheImmediately: true
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    private enum ImageError: LocalizedError {
        case unreadable, tooLarge

        var errorDescription: String? {
            switch self {
            case .unreadable: "Couldn’t read that image."
            case .tooLarge: "Choose an image smaller than 32 MB."
            }
        }
    }
}
