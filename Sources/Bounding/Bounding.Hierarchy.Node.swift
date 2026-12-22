extension Bounding.Hierarchy {
    public struct Node: Sendable {
        public let box: Bounding.Box<Scalar>
        public let first: Int
        public let count: Int
        public let second: Int

        @usableFromInline
        init(box: Bounding.Box<Scalar>, first: Int, count: Int, second: Int) {
            self.box = box
            self.first = first
            self.count = count
            self.second = second
        }
    }
}

extension Bounding.Hierarchy.Node: Swift.Equatable where Scalar: Swift.Equatable {}
extension Bounding.Hierarchy.Node: Swift.Hashable where Scalar: Swift.Hashable {}
