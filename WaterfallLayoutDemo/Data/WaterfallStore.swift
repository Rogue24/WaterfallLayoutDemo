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
        
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        for i in 1...16 {
            DispatchQueue.global().async(group: group) {
                let image = UIImage.girlImage(i)
                let maxViewSize = CGSize(width: maxViewWidth, height: (image.size.height / image.size.width) * maxViewWidth)
                let resize = CGSize(width: maxViewSize.width * 1.5, height: maxViewSize.height * 1.5)
                
                guard let decodeImg = decodeImage(image, resize: resize, space: colorSpace) else { return }
                let imgModel = ImageModel(thumbImage: decodeImg, index: i)
                
                locker.wait()
                imgModels.append(imgModel)
                locker.signal()
            }
        }
        
        group.notify(queue: .main) {
            isLoading = false
            isLoaded = true
            loadDone?()
        }
    }
    
    private static func decodeImage(_ image: UIImage, resize: CGSize, space: CGColorSpace) -> UIImage? {
        guard let cgImage = image.cgImage else {
            return nil
        }
        
        var size = resize
        if resize.width > CGFloat(cgImage.width) {
            size = CGSize(width: cgImage.width, height: cgImage.height)
        }
        
        var bitmapRawValue = CGBitmapInfo.byteOrder32Little.rawValue
        bitmapRawValue |= CGImageAlphaInfo.noneSkipFirst.rawValue
        
        guard let context = CGContext(data: nil,
                                      width: Int(size.width),
                                      height: Int(size.height),
                                      bitsPerComponent: 8,
                                      bytesPerRow: 0,
                                      space: space,
                                      bitmapInfo: bitmapRawValue) else { return nil }
        context.draw(cgImage, in: CGRect(origin: .zero, size: size))
        
        let decodeImg = context.makeImage()
        return decodeImg.map { UIImage(cgImage: $0) } ?? nil
    }
}
