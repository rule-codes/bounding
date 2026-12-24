#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Bounding
    import Testing

    extension Allocations {
        @Test
        func `Bounding box`() {
            let lower = Vector<3, Double>([0, 0, 0])
            let upper = Vector<3, Double>([1, 2, 3])
            let point = Vector<3, Double>([4, 5, 6])
            let origin = Vector<3, Double>([-1, 0.5, 0.5])
            let inverse = Vector<3, Double>([1, .infinity, .infinity])
            let box = Bounding.Box(lower: lower, upper: upper)
            let other = Bounding.Box(lower: upper, upper: point)
            Self.record("Bounding.Box.init(lower:upper:)", expected: 0) {
                Benchmark.consume(Bounding.Box(lower: lower, upper: upper))
            }
            Self.record("Bounding.Box.init(around:)", expected: 1) {
                Benchmark.consume(Bounding.Box(around: lower, upper, point))
            }
            Self.record("Bounding.Box.area", expected: 0) { Benchmark.consume(box.area) }
            Self.record("Bounding.Box.centre", expected: 0) { Benchmark.consume(box.centre) }
            Self.record("Bounding.Box.union(_:)", expected: 0) { Benchmark.consume(box.union(other)) }
            Self.record("Bounding.Box.entry(from:inverse:)", expected: 0) {
                Benchmark.consume(box.entry(from: origin, inverse: inverse))
            }
        }

        @Test
        func `Bounding hierarchy`() {
            let boxes = [
                Bounding.Box(lower: Vector<3, Double>([0, 0, 0]), upper: Vector<3, Double>([1, 1, 1])),
                Bounding.Box(lower: Vector<3, Double>([2, 0, 0]), upper: Vector<3, Double>([3, 1, 1])),
            ]
            let hierarchy = Bounding.Hierarchy(boxes)
            let origin = Vector<3, Double>([-1, 0.5, 0.5])
            let direction = Vector<3, Double>([1, 0, 0])
            let inverse = Vector<3, Double>([1, .infinity, .infinity])
            Self.record("Bounding.Hierarchy.init(_:)", expected: 3) { Benchmark.consume(Bounding.Hierarchy(boxes)) }
            Self.record("Bounding.Hierarchy.candidates(overlapping:)", expected: 1) {
                Benchmark.consume(hierarchy.candidates(overlapping: boxes[0]))
            }
            Self.record("Bounding.Hierarchy.nearest(from:along:before:hit:)", expected: 0) {
                Benchmark.consume(hierarchy.nearest(from: origin, along: direction) { _, reach in reach / 2 })
            }
            Self.record("Bounding.Hierarchy.walk(from:origin:inverse:before:box:node:hit:)", expected: 0) {
                Benchmark.consume(
                    Bounding.Hierarchy<Double>.walk(
                        from: Ordinal(0),
                        origin: origin,
                        inverse: inverse,
                        before: .infinity,
                        box: { _ in boxes[0] },
                        node: { _ in (first: 0, count: 1) },
                        hit: { _, reach in reach / 2 }
                    )
                )
            }
        }
    }
#endif
