extension Bounding.Hierarchy {
    @usableFromInline
    struct Cut {
        @usableFromInline
        let axis: Finite.Ordinal<3>
        @usableFromInline
        let limit: Scalar
        @usableFromInline
        let low: Scalar
        @usableFromInline
        let extent: Scalar

        @inlinable
        init(axis: Finite.Ordinal<3>, limit: Scalar, low: Scalar, extent: Scalar) {
            self.axis = axis
            self.limit = limit
            self.low = low
            self.extent = extent
        }
    }
}

extension Bounding.Hierarchy.Cut {
    @inlinable
    init?(_ items: ArraySlice<Bounding.Hierarchy<Scalar>.Item>, from low: Vector<3, Scalar>, across extent: Vector<3, Scalar>) {
        var best: Self?
        var least = Scalar.infinity
        for number in 0..<3 {
            guard let axis = Finite.Ordinal<3>(exactly: number), extent[axis] > 0 else { continue }
            var bins = InlineArray<16, Bounding.Hierarchy<Scalar>.Bin>(repeating: .init())
            for item in items {
                bins[Int(Self.position(of: item.centre[axis], from: low[axis], across: extent[axis]))].add(.init(box: item.box, count: 1))
            }
            var above = InlineArray<16, Scalar>(repeating: .infinity)
            var right = Bounding.Hierarchy<Scalar>.Bin()
            var bin = 15
            while bin > 0 {
                right.add(bins[bin])
                above[bin] = right.cost
                bin -= 1
            }
            var left = Bounding.Hierarchy<Scalar>.Bin()
            for bin in 0..<15 {
                left.add(bins[bin])
                let cost = left.cost + above[bin + 1]
                if cost < least {
                    least = cost
                    best = Self(axis: axis, limit: Scalar(bin + 1), low: low[axis], extent: extent[axis])
                }
            }
        }
        guard let best else { return nil }
        self = best
    }

    @inlinable
    static func position(of value: Scalar, from low: Scalar, across extent: Scalar) -> Scalar {
        Scalar.minimum(Scalar.maximum((value - low) / extent * 16, 0), 15)
    }

    @inlinable
    func partition(_ items: inout [Bounding.Hierarchy<Scalar>.Item], in range: Range<Int>) -> Int {
        var first = range.lowerBound
        var end = range.upperBound
        while first < end {
            if Self.position(of: items[first].centre[axis], from: low, across: extent) < limit {
                first += 1
            } else {
                end -= 1
                items.swapAt(first, end)
            }
        }
        return first
    }
}
