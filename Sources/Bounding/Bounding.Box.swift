extension Bounding {
    public struct Box<Scalar: BinaryFloatingPoint & Sendable>: Sendable, Hashable {
        public var lower: Vector<3, Scalar>
        public var upper: Vector<3, Scalar>

        @inlinable
        public init(lower: Vector<3, Scalar>, upper: Vector<3, Scalar>) {
            self.lower = lower
            self.upper = upper
        }

        @inlinable
        public init(around first: Vector<3, Scalar>, _ rest: Vector<3, Scalar>...) {
            self = rest.reduce(Self(lower: first, upper: first)) { $0.union(Self(lower: $1, upper: $1)) }
        }
    }
}

extension Bounding.Box {
    @inlinable
    static var nothing: Self { Self(lower: Vector(repeating: .infinity), upper: Vector(repeating: -.infinity)) }
}

extension Bounding.Box {
    @inlinable
    public var centre: Vector<3, Scalar> {
        Vector([(lower[0] + upper[0]) / 2, (lower[1] + upper[1]) / 2, (lower[2] + upper[2]) / 2])
    }

    @inlinable
    public var area: Scalar {
        let x = upper[0] - lower[0]
        let y = upper[1] - lower[1]
        let z = upper[2] - lower[2]
        return 2 * (x * y + y * z + z * x)
    }

    @inlinable
    public func union(_ other: Self) -> Self {
        Self(
            lower: Vector([Swift.min(lower[0], other.lower[0]), Swift.min(lower[1], other.lower[1]), Swift.min(lower[2], other.lower[2])]),
            upper: Vector([Swift.max(upper[0], other.upper[0]), Swift.max(upper[1], other.upper[1]), Swift.max(upper[2], other.upper[2])])
        )
    }

    @inlinable
    public func overlaps(_ other: Self) -> Bool {
        lower[0] <= other.upper[0] && other.lower[0] <= upper[0]
            && lower[1] <= other.upper[1] && other.lower[1] <= upper[1]
            && lower[2] <= other.upper[2] && other.lower[2] <= upper[2]
    }

    @inlinable
    public func entry(from origin: Vector<3, Scalar>, inverse: Vector<3, Scalar>) -> Scalar? {
        var near: Scalar = 0
        var far: Scalar = .infinity
        var axis = 0
        while axis < 3 {
            var a = (lower.components[axis] - origin.components[axis]) * inverse.components[axis]
            var b = (upper.components[axis] - origin.components[axis]) * inverse.components[axis]
            if a.isNaN { a = -.infinity }
            if b.isNaN { b = .infinity }
            if a > b { swap(&a, &b) }
            near = Swift.max(near, a)
            far = Swift.min(far, b)
            guard near <= far else { return nil }
            axis += 1
        }
        return near
    }
}
