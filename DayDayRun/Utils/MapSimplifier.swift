//
//  MapSimplifier.swift
//  DayDayRun
//
//  GPS点抽稀工具 - 使用Douglas-Peucker算法优化地图性能
//

import Foundation
import CoreLocation

struct MapSimplifier {
    /// 使用Douglas-Peucker算法对GPS点进行抽稀
    /// - Parameters:
    ///   - coordinates: 原始GPS坐标点数组
    ///   - tolerance: 容差值（度），值越大抽稀越激进，建议0.0001-0.001
    /// - Returns: 抽稀后的坐标点数组
    static func simplify(_ coordinates: [LocationCoordinate], tolerance: Double = 0.0001) -> [LocationCoordinate] {
        guard coordinates.count > 2 else {
            return coordinates
        }
        
        // 如果点数少于100，不需要抽稀
        if coordinates.count < 100 {
            return coordinates
        }
        
        // 转换为CLLocationCoordinate2D数组
        let points = coordinates.map { $0.toCLLocationCoordinate2D() }
        
        // 使用Douglas-Peucker算法抽稀
        let simplifiedPoints = douglasPeucker(points, tolerance: tolerance)
        
        // 确保起点和终点始终保留
        var result: [CLLocationCoordinate2D] = []
        if let first = points.first {
            result.append(first)
        }
        
        // 添加抽稀后的中间点（排除起点和终点）
        if simplifiedPoints.count > 2 {
            result.append(contentsOf: simplifiedPoints[1..<simplifiedPoints.count-1])
        }
        
        if let last = points.last, last.latitude != result.last?.latitude || last.longitude != result.last?.longitude {
            result.append(last)
        }
        
        // 将CLLocationCoordinate2D转换回LocationCoordinate
        // 需要从原始坐标中找到对应的LocationCoordinate
        var resultCoordinates: [LocationCoordinate] = []
        for coord in result {
            // 找到最接近的原始坐标点
            if let closest = coordinates.min(by: { 
                distance($0.toCLLocationCoordinate2D(), coord) < distance($1.toCLLocationCoordinate2D(), coord) 
            }) {
                // 避免重复添加相同的点
                if resultCoordinates.last?.id != closest.id {
                    resultCoordinates.append(closest)
                }
            }
        }
        return resultCoordinates
    }
    
    /// Douglas-Peucker算法实现
    private static func douglasPeucker(_ points: [CLLocationCoordinate2D], tolerance: Double) -> [CLLocationCoordinate2D] {
        guard points.count > 2 else {
            return points
        }
        
        // 找到距离首尾连线最远的点
        var maxDistance = 0.0
        var maxIndex = 0
        
        for i in 1..<points.count - 1 {
            let distance = perpendicularDistance(points[i], from: points[0], to: points[points.count - 1])
            if distance > maxDistance {
                maxDistance = distance
                maxIndex = i
            }
        }
        
        // 如果最远距离大于容差，递归处理
        if maxDistance > tolerance {
            // 递归处理左右两部分
            let leftPart = douglasPeucker(Array(points[0...maxIndex]), tolerance: tolerance)
            let rightPart = douglasPeucker(Array(points[maxIndex..<points.count]), tolerance: tolerance)
            
            // 合并结果（去除重复的中间点）
            return leftPart.dropLast() + rightPart
        } else {
            // 如果最远距离小于容差，只保留首尾两点
            return [points[0], points[points.count - 1]]
        }
    }
    
    /// 计算点到线段的垂直距离
    private static func perpendicularDistance(_ point: CLLocationCoordinate2D, from start: CLLocationCoordinate2D, to end: CLLocationCoordinate2D) -> Double {
        // 使用Haversine公式计算距离
        let dx = end.longitude - start.longitude
        let dy = end.latitude - start.latitude
        
        // 如果线段长度为0，返回点到起点的距离
        if dx == 0 && dy == 0 {
            return distance(point, start)
        }
        
        // 计算点到线段的垂直距离
        let numerator = abs((end.longitude - start.longitude) * (start.latitude - point.latitude) - (start.longitude - point.longitude) * (end.latitude - start.latitude))
        let denominator = sqrt(dx * dx + dy * dy)
        
        return numerator / denominator
    }
    
    /// 计算两点之间的距离（度）
    private static func distance(_ point1: CLLocationCoordinate2D, _ point2: CLLocationCoordinate2D) -> Double {
        let dx = point2.longitude - point1.longitude
        let dy = point2.latitude - point1.latitude
        return sqrt(dx * dx + dy * dy)
    }
}

