// swift-tools-version:5.9
import PackageDescription
let package = Package(name:"ab",targets:[.target(name:"Core",path:"Sources/Core"),.executableTarget(name:"dump",dependencies:["Core"],path:"Sources/dump")])
