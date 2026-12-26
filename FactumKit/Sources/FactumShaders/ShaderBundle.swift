import Foundation

/// Where the compiled Metal library lives. Used with `ShaderLibrary.bundle(_:)` on iOS.
public enum FactumShaderResources {
    public static var bundle: Bundle { .module }
}
