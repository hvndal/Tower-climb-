#if os(iOS) && canImport(CoreImage)
import CoreGraphics
import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation

/// Film grade and grain baked into a photo with Core Image, for share images (ImageRenderer
/// cannot draw shaders) and for precomputing once per photo. Safe to call off the main actor.
public enum BakedPhoto {
    private static let cubeDimension = 32
    private static let cube: Data = FilmGrade.colorCube(dimension: cubeDimension).withUnsafeBufferPointer {
        Data(buffer: $0)
    }

    /// - Parameter grain: Strength of the grain, 0 for none.
    public static func graded(_ image: CGImage, grain: Double = 0.06) -> CGImage? {
        let input = CIImage(cgImage: image)
        let grade = CIFilter.colorCubeWithColorSpace()
        grade.inputImage = input
        grade.cubeDimension = Float(cubeDimension)
        grade.cubeData = cube
        grade.colorSpace = CGColorSpace(name: CGColorSpace.sRGB)
        guard var output = grade.outputImage else { return nil }

        if grain > 0, let noise = CIFilter.randomGenerator().outputImage {
            // Grey noise at low opacity, soft-light blended.
            let grey = CIFilter.colorMatrix()
            grey.inputImage = noise
            grey.rVector = CIVector(x: 1, y: 0, z: 0, w: 0)
            grey.gVector = CIVector(x: 1, y: 0, z: 0, w: 0)
            grey.bVector = CIVector(x: 1, y: 0, z: 0, w: 0)
            grey.aVector = CIVector(x: 0, y: 0, z: 0, w: 0)
            grey.biasVector = CIVector(x: 0, y: 0, z: 0, w: CGFloat(min(grain * 3, 1)))
            let blend = CIFilter.softLightBlendMode()
            blend.inputImage = grey.outputImage
            blend.backgroundImage = output
            output = blend.outputImage ?? output
        }

        return CIContext().createCGImage(output, from: input.extent)
    }
}
#endif
