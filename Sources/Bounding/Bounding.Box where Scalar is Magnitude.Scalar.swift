public import Magnitude

extension Bounding.Box {
    public func intersection(_ other: Self) -> Self? {
        let low = Vector<3, Scalar>([Swift.max(lower[0], other.lower[0]), Swift.max(lower[1], other.lower[1]), Swift.max(lower[2], other.lower[2])])
        let high = Vector<3, Scalar>([Swift.min(upper[0], other.upper[0]), Swift.min(upper[1], other.upper[1]), Swift.min(upper[2], other.upper[2])])
        guard low[0] <= high[0], low[1] <= high[1], low[2] <= high[2] else { return nil }
        return Self(lower: low, upper: high)
    }

    public func contains(_ point: Vector<3, Scalar>) -> Bool {
        lower[0] <= point[0] && point[0] <= upper[0]
            && lower[1] <= point[1] && point[1] <= upper[1]
            && lower[2] <= point[2] && point[2] <= upper[2]
    }

    public func contains(_ other: Self) -> Bool {
        contains(other.lower) && contains(other.upper)
    }
}

extension Bounding.Box where Scalar: Magnitude.Scalar {
    public func grown(by margin: Magnitude<Scalar>) -> Self {
        let step = Vector<3, Scalar>(repeating: margin.value)
        return Self(lower: lower - step, upper: upper + step)
    }
}
