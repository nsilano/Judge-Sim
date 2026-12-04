import Foundation

/// Which cultural background a name belongs to, so a person's first and last names fit together. A person with a name that is
/// plainly Hispanic, Asian, Middle Eastern, African or Slavic gets a surname from the same background; a common American first name
/// can pair with any surname (a second-generation family), and a surname from one of those backgrounds is never handed to a first
/// name from another.
enum NameOrigins {
    enum Origin: CaseIterable { case hispanic, asian, middleEastern, african, european }

    private static func set(_ s: String) -> Set<String> { Set(s.split(separator: " ").map(String.init)) }

    static let firstByOrigin: [Origin: Set<String>] = [
        .hispanic: set("Diego Luis Tomás Carmen Lucia Rosa Sofia Pedro Esperanza Valentina Alonzo Benito Carlos Eduardo Enrique Fernando Hector Javier Joaquin Miguel Orlando Rafael Ramona Santiago Lorena Pilar Paloma Uriel Ines Dolores Teresa Marisol Mercedes Xiomara Juanita Marisa Blanca Alma Cecilia Dariela Guadalupe Jacinta Arturo Efrain Ernesto Ignacio Ramon Adriana Alejandra Ana Angelica Antonia Carmela Catalina Claudia Damaris Estrella Gabriela Josefina Karina Isabel Isabella Alondra Berenice Caridad Celia Corina Dulce Esmeralda Fabiola Graciela Itzel Jessenia Jovita Leticia Liliana Lizette Luciana Lourdes Marcela Margarita Maribel Micaela Nayeli Noemi Paola Perla Roxana Soledad Valeria Yesenia Ximena Alfonso Armando Gustavo Lorenzo Nestor Octavio Osvaldo Rodrigo Salvador Felipe Jesus Jorge Jose Juan Manuel Emilio Fabian Elisa Eva Dalia Aurora"),
        .asian: set("Mei Hiroshi Kenji Bao Arjun Anika Priya Aditya Kalani Leilani"),
        .middleEastern: set("Yasmin Fatima Noor Omar Tariq Yusuf Hamza Emre Farah Ayesha Rashida Aisha Zainab Jamila Cyrus"),
        .african: set("Kwame Kofi Emeka Chidi Olamide Adaeze Thandiwe Amara Zuri Ayanna"),
        .european: set("Nikolai Dmitri Ivan Jovan Magnus Soren Ingrid Anton Casimir Astrid Alina Tatiana Bruno Matteo Chiara Gianna Francesca Giselle"),
    ]

    static let lastByOrigin: [Origin: Set<String>] = [
        .hispanic: set("Ramirez Delgado Castillo Alvarez Salazar Reyes Ibarra Montoya Ortega Quintero Zamora Acosta Benavides Cabrera Calderon Castellanos Cortez Cruz Dominguez Espinoza Figueroa Galindo Guerrero Herrera Juarez Lucero Macias Medina Navarro Ochoa Padilla Rios Silva Toledo Valdez Aguilar Cardenas Escobar Mendoza Pacheco Serrano Trujillo Villanueva Estrada Ferreira"),
        .asian: set("Chen Nguyen Patel Kim Sato Nakamura Tran Hayashi Xiong Pham Hoang Park Choi Shah Desai Mehta Iyer Huang Lin Zhou Kaur Iwasaki Takahashi"),
        .middleEastern: set("Haddad Yilmaz Farouk Hashemi Mahmoud Khoury"),
        .african: set("Okafor Osei Mbeki Adeyemi Boateng Achebe Nwosu Oyelaran Uchenna Afolabi Mensah"),
        .european: set("Kowalski Novak Szabo Varga Petrov Volkov Ivanova Kaminski Zielinski Wojcik Jablonski Grabowski Papadopoulos Dimitriou Lindqvist Eklund Bergstrom Lindgren Rasmussen Sorensen Achterberg Jansen Bianchi Esposito Goldberg Zimmerman Moreau Duquesne"),
    ]

    /// First names a family would give almost only to a Black child in the United States; they pair with the common American
    /// surnames, not with surnames from another background.
    static let americanOnlyFirst: Set<String> = set("Darnell Jamal Keisha Tamika Imani Aaliyah Malik Terrence Deandre Jalen Lamar Latoya Lakisha Shanice Ebony Tiana Shayla Tasha Trina Monique Antoine Booker Cedric Kendrick Reggie Jarvis Janelle Latasha Latrice Shaniqua Deja Kenya Chandra Rochelle Lavonne Cherise Octavia")

    static func origin(ofFirst name: String) -> Origin? { Origin.allCases.first { firstByOrigin[$0]?.contains(name) == true } }
    static func origin(ofLast name: String) -> Origin? { Origin.allCases.first { lastByOrigin[$0]?.contains(name) == true } }

    /// Whether `first` and `last` make a believable name.
    static func fits(first: String, last: String) -> Bool {
        let f = origin(ofFirst: first), l = origin(ofLast: last)
        switch (f, l) {
        case (nil, nil): return true
        case (let a?, let b?): return a == b
        case (nil, _?):
            // A common American first name with a surname from elsewhere: a second-generation family, but never a name
            // that is itself a marker of another background.
            return !americanOnlyFirst.contains(first)
        case (_?, nil):
            // A Hispanic, Asian, African, Middle Eastern or Slavic first name with an ordinary American surname: only the
            // few cases where that is common (an American-born family with a heritage first name).
            return false
        }
    }
}
