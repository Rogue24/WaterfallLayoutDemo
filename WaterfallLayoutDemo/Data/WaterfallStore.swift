//
//  WaterfallStore.swift
//  WaterfallLayoutDemo
//
//  Created by 周健平 on 2023/6/4.
//

import UIKit

enum WaterfallStore {
    private static var imgModels: [ImageModel] = []
    
    static func makeModels() -> [WaterfallModel] {
        imgModels.map { WaterfallModel(imgModel: $0) }
    }
    
    static func makeRandomModel() -> WaterfallModel? {
        guard let imgModel = imgModels.randomElement() else { return nil }
        return WaterfallModel(imgModel: imgModel)
    }
    
    private static var isLoading = false
    private(set) static var isLoaded = false
    static var loadDone: (() -> Void)? = nil
    
    static func loadData() {
        guard !isLoaded else {
            loadDone?()
            return
        }
        
        guard !isLoading else { return }
        isLoading = true
        
        let group = DispatchGroup()
        let locker = DispatchSemaphore(value: 1)
        let maxViewWidth = min(Env.basisSceneBounds.width, Env.basisSceneBounds.height)
        let maxPixelWidth = maxViewWidth * 1.5 // 自定义尺寸策略，不使用屏幕scale。
        
        for i in 1...16 {
            DispatchQueue.global().async(group: group) {
                autoreleasepool {
                    let image = UIImage.girlImage(i)
                    guard let thumbImage = makeThumbnail(image, maxPixelWidth: maxPixelWidth) else {
                        print("生成缩略图失败：girl_\(i).jpg")
                        return
                    }
                    
                    let imgModel = ImageModel(thumbImage: thumbImage, index: i)
                    
                    locker.wait()
                    imgModels.append(imgModel)
                    locker.signal()
                }
            }
        }
        
        group.notify(queue: .main) {
            isLoading = false
            isLoaded = true
            loadDone?()
        }
    }
    
    /// 绘制缩略图
    private static func makeThumbnail(_ image: UIImage, maxPixelWidth: CGFloat) -> UIImage? {
        guard maxPixelWidth.isFinite, maxPixelWidth > 0 else {
            return nil
        }
        
        /// 核心代码：`preparingForDisplay()` --- 提前进行显示解码准备
        /// 之前直接使用`image`进行绘制，执行`image.draw`会有警告：
        ///  → draw 需要读取像素，触发解码；
        ///  → 系统进入某条 JPEG 解码路径；
        ///  → 内部申请 RGBA 像素缓冲失败；
        ///  → 打印 -6680；
        ///  → 后续处理仍成功生成图片。
        /// 现在改成：`preparingForDisplay()`先通过另一个入口完成解码准备，再去绘制；这样避开了之前产生警告的路径。
        guard let preparedImage = image.preparingForDisplay() else {
            return nil
        }
        
        let size = preparedImage.size
        guard size.width > 0, size.height > 0 else {
            return nil
        }
        
        // 保持宽高比，不放大原图
        let scale = min(maxPixelWidth / size.width, 1)
        let targetSize = CGSize(
            width: max(1, (size.width * scale).rounded(.down)),
            height: max(1, (size.height * scale).rounded(.down))
        )
        
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true // 当前资源都是不透明的JPG
        // format.preferredRange = .automatic // 根据照片内容选择，避免强行限制颜色范围
        /// preferredRange：决定允许怎样的颜色范围，由系统据此选择像素格式，不设置默认就是.automatic。
        /// .automatic：系统根据绘制内容的颜色范围，自动选择像素格式
        /// .standard：使用标准动态范围，不请求扩展动态范围
        
        return UIGraphicsImageRenderer(size: targetSize, format: format).image { _ in
            preparedImage.draw(in: CGRect(origin: .zero, size: targetSize))
        }
    }
}


















// --------- 绘制缩略图·旧实现 ---------
/*
private extension WaterfallStore {
    static func makeThumbnail(_ image: UIImage, maxPixelWidth: CGFloat, space: CGColorSpace) -> UIImage? {
        guard let preparedImage = image.preparingForDisplay(),
              let cgImage = preparedImage.cgImage
        else {
            return nil
        }
        
        let size = preparedImage.size
        guard size.width > 0, size.height > 0 else {
            return nil
        }
        
        var targetSize = CGSize(width: maxPixelWidth, height: (size.height / size.width) * maxPixelWidth)
        if targetSize.width > CGFloat(cgImage.width) {
            targetSize = CGSize(width: cgImage.width, height: cgImage.height)
        }
        
        var bitmapRawValue = CGBitmapInfo.byteOrder32Little.rawValue
        bitmapRawValue |= CGImageAlphaInfo.noneSkipFirst.rawValue
        
        guard let context = CGContext(
            data: nil,
            width: Int(targetSize.width),
            height: Int(targetSize.height),
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: bitmapRawValue
        ) else { return nil }
        
        context.draw(cgImage, in: CGRect(origin: .zero, size: targetSize))
        
        let decodeImg = context.makeImage()
        return decodeImg.map { UIImage(cgImage: $0) } ?? nil
    }
    
    static func makeThumbnail(at url: URL, maxPixelWidth: CGFloat) -> UIImage? {
        guard maxPixelWidth.isFinite, maxPixelWidth > 0 else {
            return nil
        }
        
        // 创建图片源时，不缓存完整解码图像。
        let sourceOptions = [
            kCGImageSourceShouldCache: false
        ] as CFDictionary
        
        // 从元数据读取尺寸，不需要先创建 UIImage。
        guard let source = CGImageSourceCreateWithURL(url as CFURL, sourceOptions),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let widthNumber = properties[kCGImagePropertyPixelWidth] as? NSNumber,
              let heightNumber = properties[kCGImagePropertyPixelHeight] as? NSNumber
        else {
            return nil
        }
        
        let pixelWidth = CGFloat(widthNumber.doubleValue)
        let pixelHeight = CGFloat(heightNumber.doubleValue)
        
        guard pixelWidth > 0, pixelHeight > 0 else {
            return nil
        }
        
        // EXIF 方向 5～8 在应用方向变换后，会交换显示宽高。
        let orientation = (
            properties[kCGImagePropertyOrientation] as? NSNumber
        )?.intValue ?? 1
        
        let swapsDimensions = (5...8).contains(orientation)
        let displayWidth = swapsDimensions ? pixelHeight : pixelWidth
        let displayHeight = swapsDimensions ? pixelWidth : pixelHeight
        
        // ImageIO 的尺寸参数限制的是最长边，不是宽度。
        // 从目标宽度换算最长边，并避免放大原图。
        let scale = min(maxPixelWidth / displayWidth, 1)
        let maxPixelSize = max(1, Int((max(displayWidth, displayHeight) * scale).rounded(.down)))
        
        let thumbnailOptions: [CFString: Any] = [
            // 从原图生成，而不是使用文件中可能存在的低清内嵌缩略图。
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            // 将图片方向应用到生成的像素中。
            kCGImageSourceCreateThumbnailWithTransform: true,
            // 最长边的像素上限。
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
            // 在当前后台任务内完成缩略图解码。
            kCGImageSourceShouldCacheImmediately: true
        ]
        
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbnailOptions as CFDictionary) else {
            return nil
        }
        
        // 方向已经应用到像素，UIImage 本身使用 .up。
        // 与原实现一致，scale 保持为 1。
        return UIImage(cgImage: cgImage, scale: 1, orientation: .up)
    }
}
*/
