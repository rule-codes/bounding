# bounding

Use this package when a ray has to find the nearest of many primitives it meets, such as the triangles of a mesh, and testing each one is too slow.

Class: atom.

Licence: AGPL 3.0 only, or the [commercial licence](https://rule.codes/licence), from €1,000 a year.

## Install

- `.package(url: "https://github.com/rule-codes/bounding", branch: "main")`
- `.product(name: "Bounding", package: "bounding")`

Module `Tagged` here has the same name as the one of pointfreeco/swift-tagged; to use both, write:

`.product(name: "Tagged", package: "swift-tagged", moduleAliases: ["Tagged": "PointFreeTagged"])`

## Products

- `Bounding` (library)

## Platforms

- macOS 27
- iOS 27
- tvOS 27
- watchOS 27
- visionOS 27

## Interface

### Bounding

- `Bounding` (enum)
- `Bounding.Box` (struct)
- `Bounding.Hierarchy` (struct)
- `Bounding.Hierarchy.Node` (struct)
