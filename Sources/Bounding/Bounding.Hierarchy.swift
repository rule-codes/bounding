public import Ordinal

extension Bounding {
    public struct Hierarchy<Scalar: BinaryFloatingPoint & Sendable>: Sendable {
        public let nodes: [Node]
        public let order: [Int]

        @inlinable
        public init(_ boxes: [Bounding.Box<Scalar>]) {
            var order = Array(boxes.indices)
            var nodes: [Node] = []
            nodes.reserveCapacity(Swift.max(2 * boxes.count, 1))
            let centres = boxes.map(\.centre)
            if !boxes.isEmpty {
                Self.build(0, boxes.count, boxes, centres, &order, &nodes, 4)
            }
            self.nodes = nodes
            self.order = order
        }
    }
}

extension Bounding.Hierarchy {
    @inlinable
    static func build(_ start: Int, _ end: Int, _ boxes: [Bounding.Box<Scalar>], _ centres: [Vector<3, Scalar>], _ order: inout [Int], _ nodes: inout [Node], _ leaf: Int) {
        var bounds = boxes[order[start]]
        var low = centres[order[start]]
        var high = low
        var index = start + 1
        while index < end {
            let box = boxes[order[index]]
            bounds = bounds.union(box)
            let centre = centres[order[index]]
            low = Vector([Swift.min(low[0], centre[0]), Swift.min(low[1], centre[1]), Swift.min(low[2], centre[2])])
            high = Vector([Swift.max(high[0], centre[0]), Swift.max(high[1], centre[1]), Swift.max(high[2], centre[2])])
            index += 1
        }
        let here = nodes.count
        nodes.append(Node(box: bounds, first: start, count: end - start, second: 0))
        guard end - start > leaf else { return }
        let extent = high - low
        guard extent[0] > 0 || extent[1] > 0 || extent[2] > 0 else { return }
        let bins = 16
        var bestAxis = extent[0] >= extent[1] && extent[0] >= extent[2] ? 0 : (extent[1] >= extent[2] ? 1 : 2)
        var bestBin = -1
        var bestCost = Scalar.infinity
        var axis = 0
        while axis < 3 {
            if extent[Ordinal(UInt(axis))] > 0 {
                var counts = InlineArray<16, Int>(repeating: 0)
                var bounds = InlineArray<16, Bounding.Box<Scalar>?>(repeating: nil)
                var position = start
                while position < end {
                    let item = order[position]
                    let bin = Swift.min(Int((centres[item][Ordinal(UInt(axis))] - low[Ordinal(UInt(axis))]) / extent[Ordinal(UInt(axis))] * Scalar(bins)), bins - 1)
                    counts[bin] += 1
                    bounds[bin] = bounds[bin].map { $0.union(boxes[item]) } ?? boxes[item]
                    position += 1
                }
                var rightAreas = InlineArray<16, Scalar>(repeating: 0)
                var rightCounts = InlineArray<16, Int>(repeating: 0)
                var right: Bounding.Box<Scalar>?
                var count = 0
                var bin = bins - 1
                while bin > 0 {
                    if let box = bounds[bin] { right = right.map { $0.union(box) } ?? box }
                    count += counts[bin]
                    rightAreas[bin] = right?.area ?? 0
                    rightCounts[bin] = count
                    bin -= 1
                }
                var left: Bounding.Box<Scalar>?
                count = 0
                bin = 0
                while bin < bins - 1 {
                    if let box = bounds[bin] { left = left.map { $0.union(box) } ?? box }
                    count += counts[bin]
                    if count > 0, rightCounts[bin + 1] > 0 {
                        let cost = (left?.area ?? 0) * Scalar(count) + rightAreas[bin + 1] * Scalar(rightCounts[bin + 1])
                        if cost < bestCost {
                            bestCost = cost
                            bestAxis = axis
                            bestBin = bin
                        }
                    }
                    bin += 1
                }
            }
            axis += 1
        }
        var middle = (start + end) / 2
        if bestBin >= 0 {
            func left(_ item: Int) -> Bool {
                Swift.min(Int((centres[item][Ordinal(UInt(bestAxis))] - low[Ordinal(UInt(bestAxis))]) / extent[Ordinal(UInt(bestAxis))] * Scalar(bins)), bins - 1) <= bestBin
            }
            var first = start
            var last = end - 1
            while first <= last {
                if left(order[first]) {
                    first += 1
                } else {
                    order.swapAt(first, last)
                    last -= 1
                }
            }
            middle = first
        } else {
            let chosen = bestAxis
            order[start..<end].sort { centres[$0][Ordinal(UInt(chosen))] < centres[$1][Ordinal(UInt(chosen))] }
        }
        build(start, middle, boxes, centres, &order, &nodes, leaf)
        let second = nodes.count
        build(middle, end, boxes, centres, &order, &nodes, leaf)
        nodes[here] = Node(box: bounds, first: start, count: 0, second: second)
    }
}

extension Bounding.Hierarchy {
    @inlinable
    public func nearest(
        from origin: Vector<3, Scalar>,
        along direction: Vector<3, Scalar>,
        before limit: Scalar = .infinity,
        hit: (_ primitive: Int, _ before: Scalar) -> Scalar?
    ) -> (primitive: Int, distance: Scalar)? {
        guard !nodes.isEmpty else { return nil }
        let inverse = Vector<3, Scalar>([1 / direction[0], 1 / direction[1], 1 / direction[2]])
        var best: (primitive: Int, distance: Scalar)?
        Self.walk(
            from: 0,
            origin: origin,
            inverse: inverse,
            before: limit,
            box: { nodes[$0].box },
            node: { nodes[$0].count > 0 ? (nodes[$0].first, nodes[$0].count) : (nodes[$0].second, 0) },
            hit: { position, reach in
                let primitive = order[position]
                guard let distance = hit(primitive, reach), distance < reach else { return nil }
                best = (primitive, distance)
                return distance
            }
        )
        return best
    }

    /// Walks a tree of boxes along a ray, nearest box first, the same way on the CPU and on a GPU, and gives the
    /// reach: the nearest distance a primitive was hit at, or `limit` when none was. The tree is read through
    /// `box` and `node`: a node's box, and either the first position and count of its leaf's primitives or,
    /// with a count of 0, its second child, its first child being the node after it. A node is entered only
    /// where the ray enters its box nearer than the reach, which is checked again when the node is taken from the
    /// stack; the stack holds 64 nodes, and a node beyond it is left out. `hit` is given each leaf position and the
    /// reach, and gives a distance or nil; a distance nearer than the reach becomes the reach.
    @inlinable
    @inline(__always)
    @discardableResult
    public static func walk(
        from root: Ordinal,
        origin: Vector<3, Scalar>,
        inverse: Vector<3, Scalar>,
        before limit: Scalar = .infinity,
        box: (_ node: Int) -> Bounding.Box<Scalar>,
        node: (_ node: Int) -> (first: Int, count: Int),
        hit: (_ position: Int, _ reach: Scalar) -> Scalar?
    ) -> Scalar {
        let root = Int(bitPattern: root)
        var reach = limit
        guard let entry = box(root).entry(from: origin, inverse: inverse), entry < reach else { return reach }
        var nodes = InlineArray<64, Int>(repeating: 0)
        var entries = InlineArray<64, Scalar>(repeating: 0)
        nodes[0] = root
        entries[0] = entry
        var depth = 1
        while depth > 0 {
            depth &-= 1
            let index = nodes[depth]
            guard entries[depth] < reach else { continue }
            let (first, count) = node(index)
            if count > 0 {
                var position = first
                while position < first &+ count {
                    if let distance = hit(position, reach), distance < reach { reach = distance }
                    position &+= 1
                }
                continue
            }
            let near = index &+ 1
            let far = first
            let nearEntry = box(near).entry(from: origin, inverse: inverse) ?? .infinity
            let farEntry = box(far).entry(from: origin, inverse: inverse) ?? .infinity
            let later = nearEntry <= farEntry ? (far, farEntry) : (near, nearEntry)
            let sooner = nearEntry <= farEntry ? (near, nearEntry) : (far, farEntry)
            if later.1 < reach, depth < 64 {
                nodes[depth] = later.0
                entries[depth] = later.1
                depth &+= 1
            }
            if sooner.1 < reach, depth < 64 {
                nodes[depth] = sooner.0
                entries[depth] = sooner.1
                depth &+= 1
            }
        }
        return reach
    }

    @available(*, deprecated, message: "rewrite: walk(from: Ordinal(UInt(clamping: $0)), origin: $1, inverse: $2, before: $3, box: $4, node: $5, hit: $6)")
    @_disfavoredOverload
    @inlinable
    @discardableResult
    public static func walk<Position: BinaryInteger>(
        from root: Position,
        origin: Vector<3, Scalar>,
        inverse: Vector<3, Scalar>,
        before limit: Scalar,
        box: (_ node: Int) -> Bounding.Box<Scalar>,
        node: (_ node: Int) -> (first: Int, count: Int),
        hit: (_ position: Int, _ reach: Scalar) -> Scalar?
    ) -> Scalar {
        walk(from: Ordinal(UInt(clamping: root)), origin: origin, inverse: inverse, before: limit, box: box, node: node, hit: hit)
    }

    @available(*, deprecated, message: "rewrite: walk(from: Ordinal(UInt(clamping: $0)), origin: $1, inverse: $2, box: $3, node: $4, hit: $5)")
    @_disfavoredOverload
    @inlinable
    @discardableResult
    public static func walk<Position: BinaryInteger>(
        from root: Position,
        origin: Vector<3, Scalar>,
        inverse: Vector<3, Scalar>,
        box: (_ node: Int) -> Bounding.Box<Scalar>,
        node: (_ node: Int) -> (first: Int, count: Int),
        hit: (_ position: Int, _ reach: Scalar) -> Scalar?
    ) -> Scalar {
        walk(from: Ordinal(UInt(clamping: root)), origin: origin, inverse: inverse, box: box, node: node, hit: hit)
    }
}
