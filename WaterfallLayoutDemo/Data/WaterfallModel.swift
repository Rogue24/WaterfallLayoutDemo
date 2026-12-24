//
//  WaterfallModel.swift
//  WaterfallLayoutDemo
//
//  Created by 周健平 on 2023/6/4.
//

import UIKit

struct ImageModel {
    let thumbImage: UIImage
    let index: Int
    var originImage: UIImage { .girlImage(index) }
}

class WaterfallModel {
    private let imgModel: ImageModel
    
    var thumbImage: UIImage { imgModel.thumbImage }
    var originImage: UIImage { imgModel.originImage }
    
    var imageW: CGFloat { thumbImage.size.width }
    var imageH: CGFloat { thumbImage.size.height }
    
    var isBrowsing = false
    
    init(imgModel: ImageModel) {
        self.imgModel = imgModel
    }
    
    private(set) var cellSize: CGSize = .zero
    func resetCellSize(for cellWidth: CGFloat) {
        guard cellWidth != cellSize.width else { return }
        cellSize = CGSize(width: cellWidth, height: cellWidth * (imageH / imageW))
    }
}
