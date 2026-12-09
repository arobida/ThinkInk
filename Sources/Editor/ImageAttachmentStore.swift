import UIKit

/// Images embedded in markdown notes, stored as local files and referenced
/// from the note as `attachments/<name>`. They do not sync between devices.
enum ImageAttachmentStore {
    static let prefix = "attachments/"

    static var directory: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("ThinkInk/Attachments")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private static let cache = NSCache<NSString, UIImage>()

    /// Saves a downscaled JPEG and returns its file name, or nil on failure.
    static func save(_ image: UIImage) -> String? {
        let maxSide: CGFloat = 2048
        let scale = min(1, maxSide / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let resized = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        let name = UUID().uuidString + ".jpg"
        guard let data = resized.jpegData(compressionQuality: 0.85),
              (try? data.write(to: directory.appendingPathComponent(name), options: .atomic)) != nil else { return nil }
        cache.setObject(resized, forKey: name as NSString)
        return name
    }

    static func image(named name: String) -> UIImage? {
        if let cached = cache.object(forKey: name as NSString) { return cached }
        // Names come from note text; refuse anything that could leave the folder
        guard !name.contains("/"), !name.hasPrefix("."),
              let image = UIImage(contentsOfFile: directory.appendingPathComponent(name).path) else { return nil }
        cache.setObject(image, forKey: name as NSString)
        return image
    }
}
