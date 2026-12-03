import MapKit

struct CampusPlace: Identifiable {
    var id: String { name }
    let name: String
    let coordinate: CLLocationCoordinate2D
    init(_ name: String, _ lat: Double, _ lon: Double) {
        self.name = name
        coordinate = CLLocationCoordinate2D(latitude: lat, longitude: lon)
    }
}

enum Campus {
    // The map extent includes the named stops at the edges of the hand-drawn area.
    static let region = MKCoordinateRegion(center: .init(latitude: 39.9499, longitude: -75.1901),
                                            span: .init(latitudeDelta: 0.019, longitudeDelta: 0.023))
    static let places = [
        CampusPlace("Molly Tea", 39.954938, -75.197147),
        CampusPlace("Wawa", 39.954625, -75.194630),
        CampusPlace("White Dog Cafe", 39.953554, -75.192300),
        CampusPlace("Starbucks · 34th & Walnut", 39.952879, -75.192160),
        CampusPlace("Starbucks · 1920 Commons", 39.952446, -75.198970),
        CampusPlace("CHOP", 39.947856, -75.193775),
        CampusPlace("30th Street Station", 39.955, -75.18277),
        CampusPlace("Penn Museum", 39.9493, -75.1914),
        CampusPlace("Van Pelt Library", 39.9522, -75.1932),
        CampusPlace("Penn Park", 39.9493, -75.1838),
        // Approximate outdoor demo pins; MapKit resolves walkable approaches.
        CampusPlace("Rittenhouse Square", 39.9495, -75.1719),
        CampusPlace("City Hall", 39.9526, -75.1636),
        CampusPlace("Love Park", 39.9540, -75.1657),
        CampusPlace("Schuylkill River Park", 39.9471, -75.1814)
    ]
}

enum DemoArea: String, CaseIterable, Identifiable {
    case campus = "University City", centerCity = "Center City"
    var id: String { rawValue }
    var region: MKCoordinateRegion {
        switch self {
        case .campus: return Campus.region
        case .centerCity:
            return MKCoordinateRegion(center: .init(latitude: 39.952, longitude: -75.171),
                                      span: .init(latitudeDelta: 0.025, longitudeDelta: 0.035))
        }
    }
    func contains(_ point: CLLocationCoordinate2D) -> Bool {
        switch self {
        case .campus: return Campus.contains(point)
        case .centerCity: return (39.939...39.965).contains(point.latitude) && (-75.187 ... -75.146).contains(point.longitude)
        }
    }
}

extension Campus {
    // Approximate the supplied study area in geographic coordinates, including its river edge.
    static let outline: [CLLocationCoordinate2D] = [
        .init(latitude: 39.9580, longitude: -75.1987), .init(latitude: 39.9568, longitude: -75.1816),
        .init(latitude: 39.9540, longitude: -75.1798), .init(latitude: 39.9463, longitude: -75.1818),
        .init(latitude: 39.9413, longitude: -75.1888), .init(latitude: 39.9409, longitude: -75.1956),
        .init(latitude: 39.9488, longitude: -75.2000), .init(latitude: 39.9530, longitude: -75.2002)
    ]
    static func contains(_ p: CLLocationCoordinate2D) -> Bool {
        var inside = false
        for i in outline.indices {
            let a = outline[i], b = outline[(i+1) % outline.count]
            if (a.latitude > p.latitude) != (b.latitude > p.latitude),
               p.longitude < (b.longitude-a.longitude) * (p.latitude-a.latitude) / (b.latitude-a.latitude) + a.longitude {
                inside.toggle()
            }
        }
        return inside
    }
}
