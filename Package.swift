// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "Core-Gen-Plus-GX",
    platforms: [.iOS(.v17), .tvOS(.v17), .macOS(.v14), .macCatalyst(.v17), .visionOS(.v1), .watchOS(.v9)],
    products: [.library(name: "libgenesisplus", targets: ["libgenesisplus"])],
    targets: [
        .binaryTarget(
            name: "libgenesisplus",
            url: "https://github.com/Provenance-Emu/Core-Gen-Plus-GX/releases/download/v0.1.0/libgenesisplus.xcframework.zip",
            checksum: "6215e3a27cf2a5691bcbf697806c83d3892e910144cb8818d366e99fc5e67e63"
        )
    ]
)
