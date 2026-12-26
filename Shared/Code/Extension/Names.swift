import FactumCore

/// Foundation has a `ComparisonResult` too (the result of `compare`), so the plain name is
/// ambiguous in any file that imports both. In the apps and extensions it means ours.
typealias ComparisonResult = FactumCore.ComparisonResult
