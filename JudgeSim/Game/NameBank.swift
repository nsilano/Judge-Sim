import Foundation

enum Gender { case male, female

    var label: String { self == .female ? "Female" : "Male" }
    var he: String { self == .female ? "she" : "he" }
    var him: String { self == .female ? "her" : "him" }
    var his: String { self == .female ? "her" : "his" }
    var hers: String { self == .female ? "hers" : "his" }
    var himself: String { self == .female ? "herself" : "himself" }
    var brother: String { self == .female ? "sister" : "brother" }

    /// Pronoun tokens for a person whose name token is `key`: {D.he}, {D.He}, {D.him}, {D.his}, {D.His}, {D.hers}, {D.himself}.
    func tokens(for key: String) -> [String: String] {
        ["\(key).he": he, "\(key).He": he.capitalizedFirst, "\(key).him": him, "\(key).his": his,
         "\(key).His": his.capitalizedFirst, "\(key).hers": hers, "\(key).himself": himself,
         "\(key).brother": brother]
    }
}

enum NameBank {
    static let firstNames = [
        "Marcus", "Elena", "Jamal", "Priya", "Tyler", "Rosa", "Darnell", "Mei", "Connor", "Aaliyah",
        "Diego", "Hannah", "Kwame", "Sofia", "Brandon", "Yasmin", "Luis", "Grace", "Andre", "Nadia",
        "Wesley", "Fatima", "Cody", "Imani", "Victor", "Leah", "Tomás", "Brooke", "Malik", "Ingrid",
        "Raymond", "Keisha", "Hiroshi", "Molly", "Desmond", "Carmen", "Austin", "Zara", "Nikolai", "Tamika",
        "Gavin", "Lucia", "Omar", "Erin", "Ellis", "Jordan", "Avery", "Riley", "Quinn", "Sam",
        "Dakota", "Noor", "Pedro", "Allison", "Terrence", "Bao", "Shawn", "Renee", "Arjun", "Colleen",
        "Isaiah", "Valentina", "Dmitri", "Maya", "Curtis", "Esperanza", "Frank", "Delilah", "Kenji", "Shannon",
        "Abigail", "Adrian", "Alonzo", "Amara", "Ambrose", "Anika", "Antoine", "Ariel", "Arlo", "Ashton",
        "Beatrice", "Benito", "Bethany", "Bianca", "Blake", "Bridget", "Bryce", "Caleb", "Camille", "Carlos",
        "Cassandra", "Cecil", "Celeste", "Chandler", "Charlene", "Chester", "Chiara", "Clayton", "Cleo", "Corinne",
        "Dalia", "Damon", "Dana", "Daphne", "Darius", "Deandre", "Denise", "Devon", "Dolores", "Dominic",
        "Donovan", "Dorothy", "Earl", "Ebony", "Eduardo", "Eleanor", "Elijah", "Eloise", "Emeka", "Emmett",
        "Enrique", "Esther", "Ezra", "Felicia", "Fernando", "Fiona", "Floyd", "Gabriel", "Gemma", "Gilbert",
        "Gloria", "Gordon", "Gwen", "Harold", "Harriet", "Hector", "Hollis", "Hugo", "Irene", "Ivan",
        "Jacinta", "Jada", "Jalen", "Janelle", "Jasper", "Javier", "Jerome", "Jillian", "Joaquin", "Josephine",
        "Julius", "Kai", "Kara", "Keith", "Kendra", "Kiara", "Kofi", "Lamar", "Lana", "Latoya",
        "Lawrence", "Leon", "Leonora", "Lionel", "Lorena", "Lucas", "Lydia", "Mabel", "Mason", "Matteo",
        "Maurice", "Mavis", "Miguel", "Mira", "Monique", "Nathaniel", "Nell", "Nolan", "Ophelia", "Orlando",
        "Otis", "Paloma", "Patrice", "Paulette", "Percy", "Phoebe", "Porter", "Rafael", "Ramona", "Reggie",
        "Rhiannon", "Roderick", "Rowan", "Ruby", "Rufus", "Sabrina", "Santiago", "Savannah", "Selena", "Silas",
        "Simone", "Solomon", "Stella", "Sterling", "Tabitha", "Tariq", "Teresa", "Thaddeus", "Tobias", "Trina",
        "Ulysses", "Vanessa", "Vernon", "Viola", "Wallace", "Wanda", "Xavier", "Yolanda", "Yusuf", "Zachary",
        "Zelda", "Aditya", "Ayesha", "Chidi", "Dariela", "Emre", "Farah", "Gideon", "Hamza", "Ines",
        "Jovan", "Kalani", "Leilani", "Magnus", "Nia", "Olamide", "Pilar", "Rashida", "Soren", "Thandiwe",
        "Uriel", "Wren",
        "Adaeze", "Alana", "Alicia", "Alma", "Anita", "Annette", "Antoinette", "April", "Ayanna", "Bernadette",
        "Blanca", "Bonnie", "Candace", "Carla", "Carolyn", "Cecilia", "Chandra", "Charmaine", "Cheryl", "Christina",
        "Clarissa", "Constance", "Crystal", "Danielle", "Darlene", "Deborah", "Desiree", "Destiny", "Diana", "Dominique",
        "Edith", "Eileen", "Elaine", "Elisa", "Emilia", "Estelle", "Eva", "Evelyn", "Faith", "Frances",
        "Geneva", "Georgia", "Gina", "Hazel", "Heather", "Helena", "Hope", "Ivy", "Jasmine", "Jeanette",
        "Joanna", "Jocelyn", "Joy", "Juanita", "Judith", "Julia", "Kathleen", "Kimberly", "Lakisha", "Laurel",
        "Lena", "Lillian", "Lorraine", "Lucille", "Lynette", "Marisol", "Marlene", "Martina", "Maxine", "Melinda",
        "Mercedes", "Miriam", "Nadine", "Naomi", "Natasha", "Nina", "Noelle", "Octavia", "Olive", "Pamela",
        "Penelope", "Rachel", "Regina", "Rita", "Rochelle", "Rosalind", "Roxanne", "Shanice", "Sheila", "Sherry",
        "Sonia", "Sylvia", "Tanya", "Tasha", "Tiana", "Valerie", "Vera", "Veronica", "Vivian", "Whitney",
        "Winona", "Xiomara", "Yvette", "Zoe", "Bettina", "Shayla", "Marisa", "Abel", "Alvin", "Anton",
        "Archie", "Arturo", "Augustus", "Barrett", "Benedict", "Bernard", "Booker", "Boyd", "Bradley", "Byron",
        "Calvin", "Cedric", "Clarence", "Clifford", "Cornelius", "Cyrus", "Dale", "Dexter", "Edgar", "Efrain",
        "Elliott", "Ernesto", "Everett", "Fabian", "Felix", "Franklin", "Herman", "Horace", "Ignacio", "Jarvis",
        "Kendrick", "Lonnie", "Lucius", "Malcolm", "Marlon", "Milton", "Mitchell", "Montgomery", "Nelson", "Norman",
        "Quentin", "Ramon", "Reginald", "Roland", "Roscoe", "Russell", "Stanley", "Travis", "Virgil", "Warren",
        "Wendell", "Wilbur", "Winston", "Ezekiel", "Moses", "Rodney",
        "Abby", "Ada", "Adele", "Adriana", "Agnes", "Aisha", "Alberta", "Alejandra", "Alexandra", "Alexis",
        "Alice", "Alina", "Alisha", "Allie", "Althea", "Alyssa", "Amanda", "Amber", "Amelia", "Amy",
        "Ana", "Andrea", "Angela", "Angelica", "Angie", "Anna", "Annabelle", "Annie", "Antonia", "Arlene",
        "Ashley", "Astrid", "Audrey", "Aurora", "Ava", "Barbara", "Becky", "Belinda", "Bella", "Bernice",
        "Beth", "Betty", "Beverly", "Blair", "Brenda", "Briana", "Bridgette", "Brittany", "Caitlin", "Callie",
        "Candice", "Cara", "Carlotta", "Carmela", "Carol", "Caroline", "Carrie", "Catalina", "Catherine", "Cathy",
        "Cecile", "Charlotte", "Chelsea", "Cherise", "Chloe", "Christine", "Cindy", "Claire", "Clara", "Claudia",
        "Cora", "Courtney", "Cynthia", "Daisy", "Damaris", "Darcy", "Deanna", "Debra", "Delia", "Della",
        "Diane", "Dina", "Dixie", "Donna", "Dora", "Doris", "Edna", "Elisabeth", "Ella", "Ellen",
        "Elise", "Elsa", "Emily", "Emma", "Erica", "Erika", "Esme", "Estrella", "Ethel", "Eugenia",
        "Eunice", "Faye", "Fern", "Flora", "Florence", "Francine", "Gabriela", "Gail", "Genevieve", "Georgina",
        "Geraldine", "Gianna", "Ginger", "Gladys", "Glenda", "Greta", "Guadalupe", "Gwendolyn", "Haley", "Hattie",
        "Heidi", "Helen", "Hilda", "Holly", "Ida", "Imogen", "Irma", "Isabel", "Isabella", "Jackie",
        "Jade", "Jana", "Jane", "Janet", "Janice", "Jeanne", "Jenna", "Jennifer", "Jessica", "Jo",
        "Joan", "Joann", "Jodi", "Johanna", "Jolene", "Josefina", "Joyce", "Judy", "Julianne", "Juliet",
        "June", "Justine", "Karen", "Karina", "Katherine", "Kathy", "Katie", "Kayla", "Kelsey", "Kim",
        "Kristen", "Kristina", "Lacey", "Latasha", "Laura", "Lauren", "Lavonne", "Aaron", "Abraham", "Adam",
        "Alan", "Albert", "Alex", "Alfred", "Allen", "Alton", "Amos", "Andrew", "Angelo", "Anthony",
        "Archibald", "Arnold", "Arthur", "Asa", "Barry", "Ben", "Benjamin", "Bennett", "Bertram", "Bill",
        "Billy", "Bobby", "Brady", "Brent", "Brett", "Brian", "Bruce", "Bryant", "Buck", "Burt",
        "Carl", "Carlton", "Chad", "Charles", "Chris", "Christopher", "Clark", "Claude", "Clay", "Clint",
        "Clyde", "Cole", "Colin", "Craig", "Curt", "Dallas", "Dan", "Daniel", "Darrell", "Darren",
        "Dave", "David", "Dean", "Dennis", "Derek", "Derrick", "Dewey", "Dominick", "Don", "Donald",
        "Doug", "Douglas", "Duane", "Dustin", "Dwayne", "Dwight", "Earnest", "Eddie", "Edward", "Edwin",
        "Eli", "Elmer", "Emanuel", "Emilio", "Eric", "Ernest", "Ervin", "Eugene", "Evan", "Felipe",
        "Francis", "Fred", "Frederick", "Garrett", "Gary", "Gene", "George", "Gerald", "Glen", "Glenn",
        "Grady", "Grant", "Greg", "Gregory", "Guy", "Hal", "Hank", "Harlan", "Harris", "Harvey",
        "Henry", "Herbert", "Homer", "Howard", "Hoyt", "Hubert", "Ira", "Irvin", "Isaac", "Jack",
        "Jacob", "Jake", "James", "Jared", "Jason", "Jay", "Jeff", "Jeffrey", "Jeremiah", "Jeremy",
        "Jerry", "Jesse", "Jesus", "Jim", "Jimmy", "Joe", "Joel", "John", "Johnny", "Jon",
        "Jonah", "Jonathan", "Jorge", "Jose", "Joseph", "Joshua", "Juan", "Julian", "Justin", "Kelvin",
        "Ken", "Kenneth", "Kent", "Kevin", "Kirk", "Kurt", "Kyle", "Lance", "Larry", "Lee",
        "Leland", "Leo", "Leonard", "Leroy", "Lester", "Lewis", "Lloyd", "Lonzo", "Louis", "Lowell",
        "Luke", "Luther", "Lyle", "Manuel",
        "Adelaide", "Adrienne", "Aileen", "Ainsley", "Alondra", "Annalise", "Ariana", "Arielle", "Berenice", "Brianna",
        "Brielle", "Carina", "Caridad", "Cassidy", "Celia", "Clementine", "Corina", "Dahlia", "Deja", "Delphine",
        "Dulce", "Eliana", "Elodie", "Emmeline", "Esmeralda", "Fabiola", "Felicity", "Francesca", "Gabrielle", "Giselle",
        "Graciela", "Henrietta", "Ilana", "Isadora", "Itzel", "Jacqueline", "Jamila", "Janessa", "Jessenia", "Jovita",
        "Kassandra", "Katrina", "Keziah", "Kirsten", "Larissa", "Leticia", "Liliana", "Lizette", "Luciana", "Lourdes",
        "Madeline", "Magnolia", "Marcela", "Margarita", "Maribel", "Marjorie", "Maureen", "Mckenna", "Melody", "Micaela",
        "Mirabel", "Nayeli", "Nicolette", "Noemi", "Odette", "Paola", "Perla", "Priscilla", "Rebecca", "Rosalie",
        "Rosemary", "Roxana", "Samantha", "Serena", "Shoshana", "Soledad", "Tatiana", "Theodora", "Ursula", "Valeria",
        "Violet", "Willa", "Yesenia", "Yvonne", "Zainab", "Zuri", "Kenya", "Latrice", "Shaniqua", "Tamara",
        "Toni", "Wilhelmina", "Marguerite", "Philippa", "Lucinda", "Rosalyn", "Tabatha", "Winifred", "Ximena", "Yara",
        "Zora", "Abram", "Alden", "Alfonso", "Anderson", "Archer", "Armando", "Bradford", "Brennan", "Brock",
        "Broderick", "Bruno", "Casimir", "Clifton", "Dashiell", "Deacon", "Demetrius", "Elias", "Fitzgerald", "Fletcher",
        "Forrest", "Graham", "Griffin", "Gustavo", "Irving", "Jarrett", "Jethro", "Langston", "Lazarus", "Lorenzo",
        "Marcel", "Maximilian", "Mordecai", "Nestor", "Octavio", "Osvaldo", "Percival", "Raleigh", "Rhett", "Rodrigo",
        "Salvador", "Stanford", "Theodore", "Vaughn", "Zachariah", "Zebulon"
    ]

    static let lastNames = [
        "Whitfield", "Okafor", "Ramirez", "Chen", "Kowalski", "Washington", "Nguyen", "O'Brien", "Patel", "Holloway",
        "Delgado", "Brennan", "Abernathy", "Kim", "Moreau", "Jefferson", "Castillo", "Lindqvist", "Haddad", "Mercer",
        "Thornton", "Alvarez", "Fitzgerald", "Osei", "Bianchi", "Calloway", "Sato", "Reyes", "Gallagher", "Mbeki",
        "Duquesne", "Hargrove", "Novak", "Pemberton", "Salazar", "Vance", "Achterberg", "Bishop", "Crowley", "Dorsey",
        "Esposito", "Fairbanks", "Greer", "Huxley", "Ibarra", "Jansen", "Kincaid", "Lockwood", "Montoya", "Nakamura",
        "Ortega", "Prescott", "Quintero", "Rhodes", "Szabo", "Tran", "Underwood", "Varga", "Winslow", "Yilmaz",
        "Zamora", "Ashby", "Baptiste", "Coleridge", "Dunmore", "Everly", "Farouk", "Goldberg", "Hayashi", "Ivanova",
        "Acosta", "Adeyemi", "Aldridge", "Ambrose", "Arceneaux", "Atwater", "Bachman", "Baird", "Barksdale", "Beaumont",
        "Bellamy", "Benavides", "Blackwell", "Boateng", "Bolton", "Bramlett", "Breedlove", "Brinkley", "Buchanan", "Burkhart",
        "Cabrera", "Calderon", "Carmichael", "Castellanos", "Chambers", "Chavis", "Coker", "Colvin", "Cortez", "Crenshaw",
        "Cruz", "Dalton", "Daugherty", "Deans", "Devereaux", "Dixon", "Dominguez", "Draper", "Dunbar", "Eldridge",
        "Ellington", "Emerson", "Espinoza", "Faircloth", "Farrow", "Ferrell", "Figueroa", "Flanagan", "Fontaine", "Gaines",
        "Galindo", "Garrison", "Gentry", "Godwin", "Granger", "Guerrero", "Hadley", "Hamilton", "Hardison", "Hatcher",
        "Hawkins", "Herrera", "Hines", "Holcomb", "Honeycutt", "Horne", "Ingram", "Ivey", "Jacobs", "Jernigan",
        "Juarez", "Kaminski", "Keller", "Kendrick", "Knox", "Lambert", "Langston", "Larkin", "Ledbetter", "Locklear",
        "Lowery", "Lucero", "Lyles", "Macias", "Maddox", "Mangum", "Marsh", "Massey", "McAllister", "McCrory",
        "McLeod", "Medina", "Merritt", "Monroe", "Moss", "Murchison", "Nash", "Navarro", "Norwood", "Oakley",
        "Ochoa", "Oxendine", "Pace", "Padilla", "Parrish", "Peebles", "Pennington", "Petrov", "Pinckney", "Pope",
        "Pruitt", "Quarles", "Ragland", "Rainey", "Ransom", "Redd", "Renfrow", "Rios", "Robeson", "Rollins",
        "Sampson", "Sauls", "Sellers", "Shepherd", "Silva", "Simmons", "Singletary", "Slade", "Spivey", "Stallings",
        "Strickland", "Suggs", "Swinson", "Talley", "Tate", "Teague", "Toledo", "Townsend", "Tyndall", "Upchurch",
        "Valdez", "Vick", "Wadsworth", "Walston", "Warrick", "Weatherspoon", "Whitley", "Wilder", "Womack", "Woodard",
        "Wyatt", "Yancey", "Yates", "Zimmerman", "Achebe", "Bergstrom", "Cavanaugh", "Dimitriou", "Eklund", "Ferreira",
        "Grabowski", "Hashemi", "Iwasaki", "Jablonski", "Kaur", "Lindgren", "Mahmoud", "Nwosu", "Oyelaran", "Papadopoulos",
        "Rasmussen", "Sorensen", "Takahashi", "Uchenna", "Volkov", "Wojcik", "Xiong", "Zielinski",
        "Ainsworth", "Ammons", "Arrington", "Atkinson", "Babcock", "Barefoot", "Batts", "Beasley", "Bledsoe", "Boykin",
        "Brantley", "Braswell", "Caldwell", "Canady", "Carraway", "Coble", "Cogdell", "Corbett",
        "Crumpler", "Culbreth", "Daughtry", "Deese", "Dudley", "Eason", "Edmondson", "Ellerbe", "Estrada", "Fennell",
        "Finch", "Fulcher", "Futrell", "Gaskins", "Grady", "Grantham", "Gurganus", "Hales", "Herring", "Hinson",
        "Holloman", "Hux", "Ipock", "Joyner", "Kearney", "Kornegay", "Langley", "Lassiter", "Lucas",
        "Mabry", "Matthis", "McKoy", "McLamb", "McNeill", "Medlin", "Melvin", "Mobley", "Moye", "Mumford",
        "Nobles", "Pate", "Peele", "Pender", "Perdue", "Pittman", "Purvis", "Quinlan", "Ragsdale", "Raynor",
        "Revels", "Rouse", "Sasser", "Satterfield", "Scarborough", "Skinner", "Smallwood", "Stancil", "Sutton",
        "Tew", "Thigpen", "Tillery", "Vann", "Varner", "Weathers", "Wiggins", "Worley", "Yarborough",
        "Aguilar", "Cardenas", "Escobar", "Mendoza", "Pacheco", "Serrano", "Trujillo", "Villanueva", "Afolabi", "Mensah",
        "Pham", "Hoang", "Park", "Choi", "Shah", "Desai", "Mehta", "Iyer", "Huang", "Lin",
        "Zhou", "Khoury", "Nasser", "Rahman", "Siddiqui", "Olsen", "Donnelly", "Keane", "Kavanagh", "Thibodeaux",
        "Boudreaux", "Fontenot", "Duplantis",
        "Alston", "Bagwell", "Ballard", "Barnhill", "Beaman", "Blalock", "Bowden", "Britt", "Bullard", "Burroughs",
        "Byrd", "Cannady", "Carver", "Causey", "Chadwick", "Chestnut", "Clodfelter", "Cooke", "Crisp", "Cuthbertson",
        "Dail", "Draughon", "Edgerton", "Etheridge", "Everhart", "Faison", "Farrior", "Fogleman", "Fountain",
        "Frye", "Gaddy", "Gainey", "Garriss", "Gatling", "Gibbs", "Gilchrist", "Goforth", "Guthrie", "Hailey",
        "Hamlet", "Harrell", "Hedgepeth", "Hollowell", "Holt", "Hoyle", "Jarman", "Jessup", "Kinlaw", "Koonce",
        "Lanier", "Lockamy", "Lytle", "Manning", "Massengill", "Maynard", "Mizelle", "Mozingo", "Overby",
        "Pegram", "Pilkington", "Poindexter", "Pridgen", "Rascoe", "Respass", "Shearin", "Speight",
        "Sumner", "Swindell", "Teachey", "Tolson", "Truitt", "Uzzell", "Waddell", "Whaley", "Winstead", "Wooten",
        "Yount", "Abiodun", "Banerjee", "Gutierrez", "Ishikawa", "Jankowski", "Laszlo", "Rosario", "Sandoval", "Ueda",
        "Vasquez", "Watanabe",
        "Adcock", "Albritton", "Allred", "Alford", "Almond", "Applewhite", "Armwood", "Ashe", "Askew", "Aycock",
        "Bailey", "Baines", "Barbee", "Barbour", "Barham", "Barnette", "Batchelor", "Baucom", "Beale", "Beddingfield",
        "Bembry", "Benfield", "Bethea", "Biggs", "Bivens", "Blackmon", "Blanchard", "Blount", "Bobbitt", "Boney",
        "Bost", "Boswell", "Bracey", "Bradsher", "Brannon", "Brewington", "Bridgers", "Brinson", "Broadway", "Brower",
        "Bryson", "Buffaloe", "Bullock", "Bumgarner", "Burleson", "Byers", "Cagle", "Cahoon", "Capps", "Carlisle",
        "Carpenter", "Cashwell", "Caudle", "Chamblee", "Chappell", "Cline", "Cobb", "Cockerham", "Collie", "Conyers",
        "Councill", "Covington", "Crabtree", "Craddock", "Craven", "Creech", "Cribb", "Crocker", "Davenport", "Dellinger",
        "Denning", "Dickens", "Dillard", "Dobbins", "Dobson", "Doby", "Dowdy", "Draughn", "Dunlap", "Eaker",
        "Eatmon", "Elmore", "Ennis", "Eubanks", "Ezzell", "Faulk", "Forbes", "Fowler", "Fussell", "Gaither",
        "Gallimore", "Garner", "Gaylord", "Gibbons", "Glover", "Goodson", "Gorham", "Gouge", "Greene", "Griffin",
        "Grubbs", "Gwyn", "Hairston", "Hamby", "Hardee", "Hargett", "Harrelson", "Hartsell", "Hassell", "Hawley",
        "Haywood", "Heath", "Helms", "Hendrix", "Hiatt", "Hickman", "Higgins", "Hilliard", "Hobgood", "Hocutt",
        "Holder", "Hollingsworth", "Hoots", "Hord", "Hudgins", "Huffman", "Hunnicutt", "Hyatt", "Isley", "Jarrell",
        "Jeffreys", "Jenkins", "Keel", "Kennedy", "Kerr", "Killian", "Kirby", "Knotts", "Lamm", "Lancaster",
        "Lankford", "Lassister", "Leggett", "Lineberger", "Lockhart", "Lomax", "Lovett", "Lowder", "Lyerly", "Mabe",
        "Maness", "Marley", "Mauney", "McArthur", "McCall", "McDuffie", "McGhee", "McIntyre", "McKenzie", "McLean",
        "McPhail", "Meacham", "Midgett", "Minton", "Mize", "Moody", "Moretz", "Nance", "Newsome", "Norris",
        "Odom", "Overton", "Pardue", "Parnell", "Patton", "Peed", "Penland", "Petty", "Pickett", "Pinnix",
        "Poole", "Presnell", "Proctor", "Puckett", "Rabon", "Ramsey", "Ratliff", "Register", "Respess", "Ritchie",
        "Robbins", "Rogerson", "Rountree", "Rowe", "Royster", "Saunders", "Scoggins", "Sealey", "Shaver", "Sheppard",
        "Shook", "Sikes", "Sloan", "Snipes", "Sossamon", "Southerland", "Speller", "Stamey", "Starling", "Steed",
        "Stokes", "Stroud", "Styron", "Sumrell", "Swain", "Talton", "Tatum", "Thornburg", "Tilghman", "Tingen",
        "Tolar", "Trivette", "Tunstall", "Turnage", "Twiford", "Tyson", "Upton", "Varnell", "Vestal", "Vinson",
        "Waddill", "Walden", "Ward", "Wellons", "Whichard", "Whisnant", "Whitaker", "Whitehurst", "Willoughby", "Winborne",
        "Windley", "Wrenn", "Yeargin", "Yow", "Alvarado", "Barrera", "Becerra", "Bermudez", "Camacho", "Cervantes",
        "Contreras", "Corona", "Covarrubias", "Davila", "Esparza", "Galvan", "Gallegos", "Godinez", "Hidalgo", "Jaramillo",
        "Lozano", "Maldonado", "Marquez", "Meza", "Murillo", "Nieves", "Orozco", "Pena", "Quintana", "Robles",
        "Saldana", "Santana", "Solis", "Tapia", "Urbina", "Vega", "Zavala", "Abara", "Adebayo", "Asante",
        "Danso", "Eze", "Obi", "Okeke", "Owusu", "Diallo", "Toure", "Bui", "Dang", "Duong",
        "Ngo", "Truong", "Cho", "Han",
        "Ackerman", "Amador", "Avila", "Belcher", "Boatwright", "Bolick", "Bonner", "Bouchard", "Bynum", "Callahan",
        "Cheek", "Childress", "Coley", "Combs", "Copeland", "Crawley", "Crump", "Dancy", "Dorsett", "Drew",
        "Edmonson", "Epps", "Fortune", "Foust", "Galloway", "Gooch", "Gragg", "Hager", "Hammonds", "Hester",
        "Ingle", "Lackey", "Lennon", "Lovelace", "Moose", "Narron", "Outlaw", "Privette", "Quick", "Riddick",
        "Royal", "Sessoms", "Sharpe", "Shaw", "Shepard", "Sherrill", "Sides", "Tart", "Toler", "Wainwright",
        "Wells", "Zachary",
        "Agarwal", "Akins", "Alcott", "Almeida", "Amaya", "Andrade", "Archuleta", "Ayala", "Bacchus", "Barajas",
        "Barrientos", "Bautista", "Bhatt", "Blackburn", "Bonilla", "Bowers", "Brandt", "Briggs", "Burgess", "Carrillo",
        "Castaneda", "Chakraborty", "Chandler", "Chau", "Cisneros", "Concepcion", "Cordova", "Corrigan", "Cosgrove", "Cuellar",
        "Dabney", "Dalal", "Delacroix", "Dubois", "Duarte", "Ellison", "Falcone", "Farooq", "Fitzpatrick", "Fonseca",
        "Forsythe", "Fujita", "Gonzaga", "Halloran", "Horowitz", "Iqbal", "Jimenez", "Kaplan", "Khalil", "Kimura",
        "Landry", "Leblanc", "Madrigal", "Mancini", "Mansour", "Matsumoto", "McCarthy", "McGowan", "Mejia", "Moreno",
        "Pierce", "Renfro", "Rinaldi", "Rojas", "Rosales", "Saavedra", "Shapiro", "Suarez", "Tanaka", "Tavares",
        "Toussaint", "Velasquez", "Vo", "Weiss", "Yamamoto", "Zhang", "Zuniga"
    ]

    /// Every street in the county, from the map.
    static let streets = Gazetteer.allStreets

    static let times = [
        "11:40 p.m.", "2:15 a.m.", "6:05 p.m.", "9:30 p.m.", "3:50 a.m.", "12:20 a.m.", "7:45 p.m.", "1:10 a.m."
    ]

    static let dates = [
        "March 3", "April 19", "June 7", "July 22", "August 30", "September 14", "October 2", "November 26",
        "December 11", "January 18", "February 9", "May 25"
    ]

    static let neighborhoods = [
        "Eastgate", "the Flats", "Hollis Heights", "Riverbend", "the Iron District", "Southport", "Cedar Hill", "Marrow Park"
    ]

    static let occupations: [String] = [
        // warehouse, factory and plant work
        "warehouse worker", "forklift operator", "pallet factory worker", "furniture factory worker", "textile mill operator", "cabinet maker",
        "poultry plant worker", "pork processing worker", "plastics plant operator", "sawmill operator", "lumber yard worker", "printing press operator",
        "machinist", "welder", "pipe fitter", "sheet metal worker", "tool and die maker", "packaging line worker", "bottling plant worker", "paper mill worker",
        // building trades
        "electrician's apprentice", "construction laborer", "roofer", "drywall hanger", "painter", "concrete finisher", "bricklayer", "stonemason",
        "flooring installer", "window installer", "gutter installer", "siding installer", "fence builder", "septic tank installer", "well driller",
        "HVAC installer", "plumber's helper", "demolition worker", "scaffold erector", "mobile home installer", "solar panel installer", "cell tower climber",
        "crane operator", "excavator operator", "heavy equipment operator", "highway maintenance worker", "county road crew worker", "water plant operator",
        // driving and transportation
        "rideshare driver", "delivery driver", "school bus driver", "long-haul truck driver", "tow truck driver", "garbage truck driver", "pizza delivery driver",
        "taxi driver", "propane delivery driver", "mail carrier", "courier", "forklift driver at a distribution center", "railroad track worker", "limousine driver",
        // cars and machines
        "tire technician", "oil change technician", "auto body painter", "diesel mechanic", "auto parts counter worker", "car wash attendant",
        "used car salesperson", "appliance repair technician", "boat mechanic", "small engine mechanic", "locksmith", "upholsterer",
        // food and hospitality
        "line cook", "bartender", "restaurant server", "dishwasher", "short-order cook", "baker", "butcher", "deli worker", "coffee shop barista",
        "food truck cook", "pizza cook", "hotel housekeeper", "hotel front desk clerk", "cafeteria worker", "caterer's assistant", "campground attendant",
        // retail and service counters
        "retail manager", "cashier", "grocery stocker", "dollar store clerk", "convenience store clerk", "gas station attendant", "feed store clerk",
        "cell phone store salesperson", "pharmacy technician", "laundromat attendant", "dry cleaner", "tailor", "florist", "pawn shop clerk",
        "hardware store clerk", "furniture store salesperson", "customer service representative", "call center agent", "bank teller", "loan processor",
        "insurance claims clerk", "bookkeeper", "payroll clerk", "office assistant", "medical records clerk", "front desk receptionist",
        // outdoors, farms and the coast
        "landscaper", "tree trimmer", "lawn care worker", "farmhand", "tobacco farmworker", "sweet potato packer", "hog farm worker", "egg farm worker",
        "commercial fisherman", "shrimp boat deckhand", "marina dockhand", "golf course groundskeeper", "pest control technician", "pool cleaner",
        // care, health and personal services
        "nursing assistant", "home health aide", "dental assistant", "dental hygienist", "phlebotomist", "emergency medical technician", "hospital orderly",
        "veterinary assistant", "kennel worker", "day care worker", "massage therapist", "barber", "hair stylist", "nail technician", "tattoo artist",
        "personal trainer", "fitness center desk worker", "funeral home assistant", "church secretary", "janitor", "school custodian", "security guard",
        // trades of the new economy and odd jobs
        "software tester", "freelance web designer", "photographer", "disc jockey", "church organist", "movie theater projectionist", "amusement park ride operator",
        "bowling alley attendant", "newspaper delivery contractor", "radio station board operator", "bouncer", "stagehand", "sign painter",
        // not working
        "unemployed", "college student", "community college student", "high school student", "stay-at-home parent"
    ]

    /// The youngest anyone can be and hold a job: commercial licenses start at twenty-one, bars and clubs won't hire under twenty-one,
    /// and the jobs that need a certificate or a program come a year or two after school.
    static func minimumAge(for occupation: String) -> Int {
        let l = occupation.lowercased()
        if ["truck driver", "tow truck", "garbage truck", "propane", "limousine", "taxi", "school bus", "rideshare", "bouncer", "bartender", "crane operator", "heavy equipment", "well driller"].contains(where: l.contains) { return 21 }
        if ["emergency medical", "dental hygienist", "pharmacy technician", "phlebotomist", "massage", "locksmith", "water plant", "pest control", "tattoo", "hair stylist", "nail technician", "barber", "tool and die", "pipe fitter"].contains(where: l.contains) { return 20 }
        if ["manager", "excavator", "machinist", "welder", "loan processor", "insurance claims", "bookkeeper", "payroll", "church secretary", "foreman"].contains(where: l.contains) { return 22 }
        if ["stay-at-home"].contains(where: l.contains) { return 22 }
        if l.contains("high school student") { return 0 }
        return 18
    }

    /// A job that fits the age: a student early, a skilled trade later.
    static func occupation(age: Int, using rng: inout SeededRNG) -> String {
        let fitting = occupations.filter { job in
            let l = job.lowercased()
            if l.contains("high school student") { return age <= 18 }
            if l.contains("community college") { return age <= 40 }
            if l.contains("college student") { return age <= 28 }
            return minimumAge(for: job) <= age
        }
        return rng.pick(fitting.isEmpty ? occupations : fitting)
    }

    static let backgrounds = [
        "Grew up in {HOOD}; the first in the family to finish high school.",
        "Moved to Port Hollis four years ago after losing a job upstate.",
        "Raised by a grandmother after both parents struggled with addiction.",
        "Volunteers weekends at a church food pantry, according to letters filed with the court.",
        "Has lived in the same apartment in {HOOD} for eleven years.",
        "Dropped out of community college to care for a sick parent.",
        "Served four years in the Navy; honorably discharged.",
        "Has a documented history of depression and anxiety.",
        "Coaches a youth soccer team in {HOOD}.",
        "Was in foster care from age 9 to 18."
    ]

    /// A background line that fits the person's age and situation.
    static func background(age: Int, occupation: String, rng: inout SeededRNG) -> String {
        let lower = occupation.lowercasedPhrase
        let inHighSchool = lower.contains("high school")
        let inCollege = lower.contains("student") || lower.contains("freshman")
        let fits = backgrounds.filter { line in
            if line.contains("finish high school") { return !inHighSchool }
            if line.contains("losing a job") { return age >= 23 && !inHighSchool && !inCollege }
            if line.contains("eleven years") { return age >= 30 }
            if line.contains("Dropped out of community college") { return age >= 20 && !inCollege && !inHighSchool }
            if line.contains("Navy") { return age >= 24 && !inHighSchool && !inCollege }
            if line.contains("Coaches") { return age >= 22 }
            if line.contains("foster care from age 9 to 18") { return age >= 18 }
            return true
        }
        return rng.pick(fits.isEmpty ? backgrounds : fits)
    }

    static let priorOffenses = [
        "Petty Theft (misdemeanor), 6 months probation",
        "Possession of a Controlled Substance, completed Drug Court",
        "Disorderly Conduct, $300 fine",
        "DUI, 3 years probation",
        "Simple Assault, 30 days jail",
        "Criminal Mischief, restitution ordered",
        "Receiving Stolen Property (felony), 14 months prison",
        "Burglary (felony), 3 years prison",
        "Resisting Arrest, 10 days jail",
        "Grand Theft (felony), 2 years probation"
    ]

    static let femaleFirstNames: Set<String> = ["Elena", "Priya", "Rosa", "Mei", "Aaliyah", "Hannah", "Sofia", "Yasmin", "Grace", "Nadia", "Fatima", "Imani", "Leah", "Brooke", "Ingrid", "Keisha", "Molly", "Carmen", "Zara", "Tamika", "Lucia", "Erin", "Avery", "Riley", "Quinn", "Dakota", "Noor", "Allison", "Renee", "Colleen", "Valentina", "Maya", "Esperanza", "Delilah", "Shannon", "Abigail", "Amara", "Anika", "Ariel", "Beatrice", "Bethany", "Bianca", "Bridget", "Camille", "Cassandra", "Celeste", "Charlene", "Chiara", "Cleo", "Corinne", "Dalia", "Dana", "Daphne", "Denise", "Dolores", "Dorothy", "Ebony", "Eleanor", "Eloise", "Esther", "Felicia", "Fiona", "Gemma", "Gloria", "Gwen", "Harriet", "Irene", "Jacinta", "Jada", "Janelle", "Jillian", "Josephine", "Kara", "Kendra", "Kiara", "Lana", "Latoya", "Leonora", "Lorena", "Lydia", "Mabel", "Mavis", "Mira", "Monique", "Nell", "Ophelia", "Paloma", "Patrice", "Paulette", "Phoebe", "Ramona", "Rhiannon", "Ruby", "Sabrina", "Savannah", "Selena", "Simone", "Stella", "Tabitha", "Teresa", "Trina", "Vanessa", "Viola", "Wanda", "Yolanda", "Zelda", "Ayesha", "Dariela", "Farah", "Ines", "Kalani", "Leilani", "Nia", "Pilar", "Rashida", "Thandiwe", "Wren", "Adaeze", "Alana", "Alicia", "Alma", "Anita", "Annette", "Antoinette", "April", "Ayanna", "Bernadette", "Blanca", "Bonnie", "Candace", "Carla", "Carolyn", "Cecilia", "Chandra", "Charmaine", "Cheryl", "Christina", "Clarissa", "Constance", "Crystal", "Danielle", "Darlene", "Deborah", "Desiree", "Destiny", "Diana", "Dominique", "Edith", "Eileen", "Elaine", "Elisa", "Emilia", "Estelle", "Eva", "Evelyn", "Faith", "Frances", "Geneva", "Georgia", "Gina", "Hazel", "Heather", "Helena", "Hope", "Ivy", "Jasmine", "Jeanette", "Joanna", "Jocelyn", "Joy", "Juanita", "Judith", "Julia", "Kathleen", "Kimberly", "Lakisha", "Laurel", "Lena", "Lillian", "Lorraine", "Lucille", "Lynette", "Marisol", "Marlene", "Martina", "Maxine", "Melinda", "Mercedes", "Miriam", "Nadine", "Naomi", "Natasha", "Nina", "Noelle", "Octavia", "Olive", "Pamela", "Penelope", "Rachel", "Regina", "Rita", "Rochelle", "Rosalind", "Roxanne", "Shanice", "Sheila", "Sherry", "Sonia", "Sylvia", "Tanya", "Tasha", "Tiana", "Valerie", "Vera", "Veronica", "Vivian", "Whitney", "Winona", "Xiomara", "Yvette", "Zoe", "Bettina", "Shayla", "Marisa", "Abby", "Ada", "Adele", "Adriana", "Agnes", "Aisha", "Alberta", "Alejandra", "Alexandra", "Alexis", "Alice", "Alina", "Alisha", "Allie", "Althea", "Alyssa", "Amanda", "Amber", "Amelia", "Amy", "Ana", "Andrea", "Angela", "Angelica", "Angie", "Anna", "Annabelle", "Annie", "Antonia", "Arlene", "Ashley", "Astrid", "Audrey", "Aurora", "Ava", "Barbara", "Becky", "Belinda", "Bella", "Bernice", "Beth", "Betty", "Beverly", "Blair", "Brenda", "Briana", "Bridgette", "Brittany", "Caitlin", "Callie", "Candice", "Cara", "Carlotta", "Carmela", "Carol", "Caroline", "Carrie", "Catalina", "Catherine", "Cathy", "Cecile", "Charlotte", "Chelsea", "Cherise", "Chloe", "Christine", "Cindy", "Claire", "Clara", "Claudia", "Cora", "Courtney", "Cynthia", "Daisy", "Damaris", "Darcy", "Deanna", "Debra", "Delia", "Della", "Diane", "Dina", "Dixie", "Donna", "Dora", "Doris", "Edna", "Elisabeth", "Ella", "Ellen", "Elise", "Elsa", "Emily", "Emma", "Erica", "Erika", "Esme", "Estrella", "Ethel", "Eugenia", "Eunice", "Faye", "Fern", "Flora", "Florence", "Francine", "Gabriela", "Gail", "Genevieve", "Georgina", "Geraldine", "Gianna", "Ginger", "Gladys", "Glenda", "Greta", "Guadalupe", "Gwendolyn", "Haley", "Hattie", "Heidi", "Helen", "Hilda", "Holly", "Ida", "Imogen", "Irma", "Isabel", "Isabella", "Jackie", "Jade", "Jana", "Jane", "Janet", "Janice", "Jeanne", "Jenna", "Jennifer", "Jessica", "Jo", "Joan", "Joann", "Jodi", "Johanna", "Jolene", "Josefina", "Joyce", "Judy", "Julianne", "Juliet", "June", "Justine", "Karen", "Karina", "Katherine", "Kathy", "Katie", "Kayla", "Kelsey", "Kim", "Kristen", "Kristina", "Lacey", "Latasha", "Laura", "Lauren", "Lavonne", "Adelaide", "Adrienne", "Aileen", "Ainsley", "Alondra", "Annalise", "Ariana", "Arielle", "Berenice", "Brianna", "Brielle", "Carina", "Caridad", "Cassidy", "Celia", "Clementine", "Corina", "Dahlia", "Deja", "Delphine", "Dulce", "Eliana", "Elodie", "Emmeline", "Esmeralda", "Fabiola", "Felicity", "Francesca", "Gabrielle", "Giselle", "Graciela", "Henrietta", "Ilana", "Isadora", "Itzel", "Jacqueline", "Jamila", "Janessa", "Jessenia", "Jovita", "Kassandra", "Katrina", "Keziah", "Kirsten", "Larissa", "Leticia", "Liliana", "Lizette", "Luciana", "Lourdes", "Madeline", "Magnolia", "Marcela", "Margarita", "Maribel", "Marjorie", "Maureen", "Mckenna", "Melody", "Micaela", "Mirabel", "Nayeli", "Nicolette", "Noemi", "Odette", "Paola", "Perla", "Priscilla", "Rebecca", "Rosalie", "Rosemary", "Roxana", "Samantha", "Serena", "Shoshana", "Soledad", "Tatiana", "Theodora", "Ursula", "Valeria", "Violet", "Willa", "Yesenia", "Yvonne", "Zainab", "Zuri", "Kenya", "Latrice", "Shaniqua", "Tamara", "Toni", "Wilhelmina", "Marguerite", "Philippa", "Lucinda", "Rosalyn", "Tabatha", "Winifred", "Ximena", "Yara", "Zora"]

    /// Names for a business, church, or school the story calls "{V}, a bakery" and the like, so that no person's name sits where a business should.
    static let businessNames = ["Maple Corner", "Blue Heron", "Harbor Light", "Pine Ridge", "Red Barn", "Two Rivers", "Cedar Hollow", "Millstone", "Lantern Hill", "Copper Kettle",
                                "Oak and Ivy", "Northgate", "Stony Creek", "Willow Bend", "Fox Run", "Granite Point", "Bluebird", "Old Mill", "Crossroads", "Riverside",
                                "Prairie Wind", "Hickory Lane", "Cardinal", "Silver Maple", "Founders", "Stonebridge", "Meadowbrook", "Lakeshore", "Highland", "Brightwater",
                                "Evergreen", "Cobblestone", "Wagon Wheel", "Iron Gate", "Mill Creek", "Southern Pines", "Hearthside", "Magnolia Square", "Dogwood", "Sandhill"]
    static let churchNames = ["Grace Fellowship", "Mount Zion", "New Hope", "Calvary", "Bethel", "Cornerstone", "Faith Chapel", "Living Water", "Trinity", "Mount Olive", "Shiloh", "Bethany"]

    /// A business or church name nobody else in `used` has.
    static func organization(church: Bool, using rng: inout SeededRNG, excluding used: inout Set<String>) -> String {
        let pool = church ? churchNames : businessNames
        for _ in 0..<40 {
            let name = pool[rng.int(0...(pool.count - 1))]
            if !used.contains(name) { used.insert(name); return name }
        }
        return pool[rng.int(0...(pool.count - 1))]
    }

    static func gender(of fullName: String) -> Gender {
        femaleFirstNames.contains(fullName.components(separatedBy: " ").first ?? "") ? .female : .male
    }

    static func person(using rng: inout SeededRNG, excluding used: inout Set<String>, gender: Gender?) -> String {
        guard let gender else { return person(using: &rng, excluding: &used) }
        for _ in 0..<60 {
            var trial = used
            let name = person(using: &rng, excluding: &trial)
            if self.gender(of: name) == gender { used = trial; return name }
        }
        return person(using: &rng, excluding: &used)
    }

    /// Surnames that also name places in the county, so no one shares a name with a street, town, or county.
    static let placeWords: Set<String> = {
        let places = streets + ["Port Hollis", "Wexley", "Cane Creek", "Dunmore Mills", "Bayard", "Hollis", "Robeson", "Riverbend", "Harbor Point", "Cedar Hill"]
        return Set(places.flatMap { $0.components(separatedBy: " ") })
    }()
    static let personSurnames = lastNames.filter { !placeWords.contains($0) }

    /// A new person whose full name nobody in `taken` already has. Sharing only a first or a last name is fine.
    static func person(using rng: inout SeededRNG, excluding used: inout Set<String>, gender: Gender? = nil,
                       avoiding taken: Set<String>) -> String {
        for _ in 0..<400 {
            var trial = used
            let name = person(using: &rng, excluding: &trial, gender: gender)
            if !taken.contains(name) { used = trial; return name }
        }
        // Practically unreachable: build one by hand from the full lists.
        for first in firstNames.shuffled(using: &rng) where gender.map({ self.gender(of: first) == $0 }) ?? true {
            for last in personSurnames where NameOrigins.fits(first: first, last: last) && !taken.contains("\(first) \(last)") && !used.contains("\(first) \(last)") {
                used.insert("\(first) \(last)")
                return "\(first) \(last)"
            }
        }
        return person(using: &rng, excluding: &used, gender: gender)
    }

    /// Surnames given to new people lately, across cases, so the same family name doesn't turn up case after case.
    nonisolated(unsafe) static var recentSurnames: [String] = []

    /// A first and last name from the same background. Surnames from another background go to a common American first name
    /// only now and then, as second-generation families do.
    private static func plausiblePair(using rng: inout SeededRNG) -> String {
        for _ in 0..<80 {
            let first = rng.pick(firstNames), last = rng.pick(personSurnames)
            guard NameOrigins.fits(first: first, last: last) else { continue }
            // Most of the county's surnames from elsewhere belong to people with names from there too.
            if NameOrigins.origin(ofFirst: first) == nil, NameOrigins.origin(ofLast: last) != nil, !rng.chance(0.35) { continue }
            return "\(first) \(last)"
        }
        return "\(rng.pick(["James", "Mary", "Robert", "Linda"])) \(rng.pick(personSurnames))"
    }

    static func person(using rng: inout SeededRNG, excluding used: inout Set<String>) -> String {
        for attempt in 0..<170 {
            let name = plausiblePair(using: &rng)
            let last = name.components(separatedBy: " ").last ?? name
            let recent = attempt < 150 && recentSurnames.contains(last)
            if !used.contains(name) && !used.contains(last) && !recent {
                used.insert(name)
                used.insert(last)
                recentSurnames.append(last)
                if recentSurnames.count > 600 { recentSurnames.removeFirst(recentSurnames.count - 600) }
                return name
            }
        }
        return plausiblePair(using: &rng)
    }
}
