import MapKit
import SwiftUI

struct RouteMap: UIViewRepresentable {
    let path: [CLLocationCoordinate2D]
    let traces: [[CLLocationCoordinate2D]]
    let walking: Bool
    let bandColor: Color
    let stops: [CampusPlace]
    let livePoint: CLLocationCoordinate2D?
    let start: CLLocationCoordinate2D?
    let following: Bool
    let editable: Bool
    let area: DemoArea
    let pin: (CampusPlace) -> Void
    let reshape: (CLLocationCoordinate2D) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        let configuration = MKStandardMapConfiguration(elevationStyle: .flat, emphasisStyle: .muted)
        map.preferredConfiguration = configuration
        map.isRotateEnabled = false
        map.isPitchEnabled = false
        map.showsCompass = false
        map.delegate = context.coordinator
        map.setRegion(area.region, animated: false)
        context.coordinator.installGestures(on: map)
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        context.coordinator.update(self, on: map)
    }

    final class Point: NSObject, MKAnnotation {
        let place: CampusPlace
        var title: String? { place.name }
        @objc dynamic var coordinate: CLLocationCoordinate2D
        init(_ place: CampusPlace) { self.place = place; coordinate = place.coordinate }
    }

    final class Coordinator: NSObject, MKMapViewDelegate, UIGestureRecognizerDelegate {
        private var model: RouteMap
        private var band: MKPolyline?
        private var covered: [MKPolyline] = []
        private var markers: [String: Point] = [:]
        private let drag = UIPanGestureRecognizer()
        private let doubleTap = UITapGestureRecognizer()
        init(_ model: RouteMap) { self.model = model }

        func installGestures(on map: MKMapView) {
            drag.addTarget(self,action:#selector(didDrag(_:)))
            drag.maximumNumberOfTouches = 1
            drag.delegate = self
            doubleTap.numberOfTapsRequired = 2
            doubleTap.addTarget(self,action:#selector(didDoubleTap(_:)))
            doubleTap.delegate = self
            map.addGestureRecognizer(drag)
            map.addGestureRecognizer(doubleTap)
            for recognizer in map.gestureRecognizers ?? [] where recognizer !== drag && recognizer is UIPanGestureRecognizer {
                recognizer.require(toFail: drag)
            }
        }
        func gestureRecognizer(_ gesture: UIGestureRecognizer,
                               shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            // Give dropping a stop precedence over MapKit's double-tap zoom.
            guard gesture === doubleTap, let otherTap = other as? UITapGestureRecognizer else { return false }
            return otherTap.numberOfTapsRequired == 2 && otherTap.numberOfTouchesRequired == 1
        }

        func gestureRecognizer(_ gesture: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            gesture === doubleTap && other is UITapGestureRecognizer
        }

        func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
            guard model.editable, let map = g.view as? MKMapView else { return false }
            if g === drag {
                let offset = drag.translation(in: map)
                let current = drag.location(in: map)
                let point = CGPoint(x:current.x-offset.x,y:current.y-offset.y)
                let vertices = model.path.map { map.convert($0,toPointTo:map) }
                return zip(vertices,vertices.dropFirst()).contains { a,b in
                    let dx = b.x-a.x, dy = b.y-a.y, len = dx*dx+dy*dy
                    let t = len == 0 ? 0 : min(1,max(0,((point.x-a.x)*dx+(point.y-a.y)*dy)/len))
                    return hypot(point.x-a.x-t*dx,point.y-a.y-t*dy) < 12
                }
            }
            return true
        }
        @objc private func didDrag(_ gesture: UIPanGestureRecognizer) {
            if gesture.state == .ended { addPoint(gesture) }
        }
        @objc private func didDoubleTap(_ gesture: UITapGestureRecognizer) { addPoint(gesture) }
        private func addPoint(_ gesture: UIGestureRecognizer) {
            guard let map = gesture.view as? MKMapView, model.editable else { return }
            let coordinate = map.convert(gesture.location(in:map),toCoordinateFrom:map)
            if DemoArea.allCases.contains(where: { $0.contains(coordinate) }) || model.start.map({ !Campus.contains($0) }) == true {
                model.reshape(coordinate)
            }
        }

        func update(_ new: RouteMap, on map: MKMapView) {
            let old = model
            model = new
            if new.area != old.area {
                map.setRegion(new.area.region, animated: true)
            } else if new.following, let fix = new.livePoint {
                if !old.following || old.livePoint?.latitude != fix.latitude || old.livePoint?.longitude != fix.longitude {
                    map.setCenter(fix, animated: old.following)
                }
            } else if old.start == nil, let origin = new.start {
                map.setCenter(origin, animated: false)
            }
            if !equal(old.path,new.path) || (band == nil && new.path.count > 1) {
                if let band { map.removeOverlay(band) }
                band = nil
                if new.path.count > 1 {
                    let line = MKPolyline(coordinates:new.path,count:new.path.count)
                    line.title = "Planned route"
                    band = line
                    map.addOverlay(line,level:.aboveRoads)
                }
            }
            if old.traces.count != new.traces.count || !zip(old.traces,new.traces).allSatisfy({ equal($0,$1) }) || old.walking != new.walking || !equal(old.path,new.path) {
                map.removeOverlays(covered)
                covered = new.traces.filter { $0.count >= 2 }.map { segment in
                    let line = MKPolyline(coordinates:segment,count:segment.count)
                    line.title = "Walked"
                    return line
                }
                map.addOverlays(covered,level:.aboveRoads)
            }
            if old.bandColor != new.bandColor || old.walking != new.walking {
                for line in [band].compactMap({$0}) + covered {
                    if let renderer = map.renderer(for:line) as? MKPolylineRenderer {
                        style(renderer, line:line)
                        renderer.setNeedsDisplay()
                    }
                }
            }
            var expected = Dictionary(uniqueKeysWithValues: Campus.places.map { ($0.id,$0) })
            for stop in new.stops { expected[stop.id] = stop }
            if let c = new.start { expected["Start / finish"] = CampusPlace("Start / finish",c.latitude,c.longitude) }
            if let c = new.livePoint { expected["You"] = CampusPlace("You",c.latitude,c.longitude) }
            for key in Array(markers.keys) where expected[key] == nil {
                if let removed = markers.removeValue(forKey:key) { map.removeAnnotation(removed) }
            }
            for (key,place) in expected {
                if let point = markers[key] {
                    if point.coordinate.latitude != place.coordinate.latitude || point.coordinate.longitude != place.coordinate.longitude {
                        point.coordinate = place.coordinate
                    }
                    if let view = map.view(for:point) { configure(view, point:point) }
                } else {
                    let point = Point(place)
                    markers[key] = point
                    map.addAnnotation(point)
                }
            }
        }
        private func equal(_ a:[CLLocationCoordinate2D], _ b:[CLLocationCoordinate2D]) -> Bool {
            a.count == b.count && zip(a,b).allSatisfy { $0.latitude == $1.latitude && $0.longitude == $1.longitude }
        }
        private func style(_ renderer: MKPolylineRenderer, line: MKPolyline) {
            let upcoming = model.walking && line.title == "Planned route"
            renderer.strokeColor = UIColor(upcoming ? Color.secondaryInk.opacity(0.65) : model.bandColor)
            renderer.lineWidth = upcoming ? 3 : 5
            renderer.lineCap = .round; renderer.lineJoin = .round
        }
        func mapView(_ map: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            guard let line = overlay as? MKPolyline else { return MKOverlayRenderer(overlay:overlay) }
            let renderer = MKPolylineRenderer(polyline:line)
            style(renderer,line:line)
            return renderer
        }
        func mapView(_ map: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            guard let point = annotation as? Point else { return nil }
            let view = map.dequeueReusableAnnotationView(withIdentifier:"CampusPlace") ?? MKAnnotationView(annotation:point,reuseIdentifier:"CampusPlace")
            if view.gestureRecognizers?.contains(where: { $0.name == "Pin place" }) != true {
                let tap = UITapGestureRecognizer(target:self,action:#selector(tappedMarker(_:)))
                tap.name = "Pin place"
                view.addGestureRecognizer(tap)
            }
            view.annotation = point
            configure(view,point:point)
            return view
        }
        private func configure(_ view: MKAnnotationView, point: Point) {
            let name = point.place.name
            let position = name == "You" || name == "Start / finish"
            let pinned = model.stops.contains {$0.id == name}
            let label = view.viewWithTag(1) as? UILabel ?? UILabel()
            let dot = view.viewWithTag(2) ?? UIView()
            if label.superview == nil {
                label.tag = 1; dot.tag = 2
                view.addSubview(label); view.addSubview(dot)
            }
            label.text = name
            label.font = UIFont(name:"Inter-SemiBold",size:11)
            label.textColor = UIColor(Color.ink)
            label.textAlignment = .center
            label.backgroundColor = .white.withAlphaComponent(0.94)
            label.layer.cornerRadius = 8; label.clipsToBounds = true
            label.isHidden = position
            let diameter: CGFloat = name == "You" ? 17 : pinned || position ? 12 : 8
            let labelWidth = ceil(label.intrinsicContentSize.width) + 10
            let w = position ? diameter : diameter + 3 + labelWidth
            view.bounds = CGRect(x:0,y:0,width:w,height:20)
            view.centerOffset = CGPoint(x:(w-diameter)/2,y:0)
            dot.frame = CGRect(x:0,y:(20-diameter)/2,width:diameter,height:diameter)
            dot.layer.cornerRadius = diameter/2
            dot.backgroundColor = name == "You" ? UIColor(Color.ink) : (pinned || position ? .white : UIColor(Color.secondaryInk))
            dot.layer.borderColor = name == "You" ? UIColor.white.cgColor : UIColor(Color.ink).cgColor
            dot.layer.borderWidth = position || pinned ? 2 : 0.8
            label.frame = CGRect(x:diameter+3,y:1,width:labelWidth,height:18)
            view.collisionMode = .rectangle
            view.displayPriority = position || pinned ? .required : .defaultHigh
            view.zPriority = name == "You" ? .max : (pinned || position ? .defaultSelected : .defaultUnselected)
            view.isAccessibilityElement = true
            view.accessibilityIdentifier = "campus-place-" + name
            view.accessibilityLabel = name
            view.accessibilityTraits = position ? .staticText : .button
            view.canShowCallout = false
        }
        @objc private func tappedMarker(_ gesture: UITapGestureRecognizer) {
            guard let point = (gesture.view as? MKAnnotationView)?.annotation as? Point,
                  model.editable, point.place.name != "You", point.place.name != "Start / finish" else { return }
            model.pin(point.place)
        }
        func mapView(_ map: MKMapView, didSelect view: MKAnnotationView) {
            guard let point = view.annotation as? Point else { return }
            map.deselectAnnotation(point,animated:false)
        }
    }
}
