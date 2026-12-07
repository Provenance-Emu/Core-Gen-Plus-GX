// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "Core-Gen-Plus-GX",
    platforms: [.iOS(.v17), .tvOS(.v17), .macOS(.v14), .macCatalyst(.v17), .visionOS(.v1), .watchOS("9.3")],
    products: [.library(name: "libgenesisplus", targets: ["libgenesisplus"])],
    targets: [
        .binaryTarget(
            name: "libgenesisplus",
            url: "https://github.com/Provenance-Emu/Core-Gen-Plus-GX/releases/download/v0.1.0/libgenesisplus.xcframework.zip",
            checksum: "7ddb9ba96ec40fb815aed3bff1c66f60bd54d178ab8956c4c877e953ec3822f6"
        )
    ]
)
