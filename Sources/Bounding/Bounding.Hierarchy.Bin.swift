extension Bounding.Hierarchy {
    @usableFromInline
    struct Bin {
        @usableFromInline
        var box: Bounding.Box<Scalar>
        @usableFromInline
        var count: Int

        @inlinable
        init(box: Bounding.Box<Scalar> = .nothing, count: Int = 0) {
            self.box = box
            self.count = count
        }
    }
}

extension Bounding.Hierarchy.Bin {
    @inlinable
    var cost: Scalar { count > 0 ? box.area * Scalar(count) : .infinity }

    @inlinable
    mutating func add(_ other: Self) {
        guard other.count > 0 else { return }
        box = box.union(other.box)
        count += other.count
    }
}
