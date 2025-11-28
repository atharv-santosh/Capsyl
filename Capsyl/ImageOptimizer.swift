//
//  ImageOptimizer.swift
//  Capsyl
//
//  Created by Atharv Santosh on 9/16/25.
//

import UIKit
import ImageIO

class ImageOptimizer {

    private static let maxImageSize: CGFloat = 800
    private static let compressionQuality: CGFloat = 0.7

    static func optimizeImageForStorage(_ image: UIImage) -> Data? {

        let resizedImage = resizeImageIfNeeded(image)

        return resizedImage.jpegData(compressionQuality: compressionQuality)
    }

    private static func resizeImageIfNeeded(_ image: UIImage) -> UIImage {
        let size = image.size

        guard size.width > maxImageSize || size.height > maxImageSize else {
            return image
        }

        let aspectRatio = size.width / size.height
        let newSize: CGSize

        if size.width > size.height {

            newSize = CGSize(width: maxImageSize, height: maxImageSize / aspectRatio)
        } else {

            newSize = CGSize(width: maxImageSize * aspectRatio, height: maxImageSize)
        }

        UIGraphicsBeginImageContextWithOptions(newSize, false, 1.0)
        image.draw(in: CGRect(origin: .zero, size: newSize))
        let resizedImage = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()

        return resizedImage ?? image
    }

    static func getImageMemoryUsage(_ image: UIImage) -> Int {
        guard let cgImage = image.cgImage else { return 0 }
        return cgImage.width * cgImage.height * 4
    }

    static func createThumbnail(from image: UIImage, size: CGSize) -> UIImage? {
        UIGraphicsBeginImageContextWithOptions(size, false, 1.0)
        image.draw(in: CGRect(origin: .zero, size: size))
        let thumbnail = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()
        return thumbnail
    }
}
