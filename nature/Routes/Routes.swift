import Foundation

/// A step of a route. `id` is stored in Clerk: never change or reuse it.
nonisolated struct Step: Identifiable, Hashable, Sendable {
    let id: Int
    let name: String
    let symbol: String
    /// Empty for the review: its questions come from the route's mistakes.
    let questions: [Int]
    var isReview: Bool { id % 100 == Route.reviewNumber }
}

nonisolated struct Route: Identifiable, Hashable, Sendable {
    static let reviewNumber = 99
    static let minimumReviewCount = 10

    let id: Int
    let name: String
    let topic: Topic
    let steps: [Step]

    var reviewStepID: Int { id * 100 + Self.reviewNumber }
    var questions: [Int] { steps.flatMap(\.questions) }

    fileprivate init(_ id: Int, _ name: String, _ topic: Topic, _ steps: [(String, String, [Int])]) {
        self.id = id
        self.name = name
        self.topic = topic
        self.steps = steps.enumerated().map { i, p in
            Step(id: id * 100 + i + 1, name: p.0, symbol: p.1, questions: p.2)
        } + [Step(id: id * 100 + Self.reviewNumber, name: "Repaso general", symbol: "trophy.fill", questions: [])]
    }
}

/// To add steps to a route, put them after the last one: the `id` comes from the position.
nonisolated enum Routes {
    static let steps = all.flatMap(\.steps)

    static func route(for step: Int) -> Route? { all.first { $0.id == step / 100 } }

    private static let routeByQuestion = Dictionary(
        uniqueKeysWithValues: all.flatMap { r in r.questions.map { ($0, r) } }
    )

    static func route(forQuestion n: Int) -> Route? { routeByQuestion[n] }

    static let all: [Route] = [
        Route(1, "México prehispánico", .prehispanic, [
            ("Épocas prehispánicas", "hourglass", [0, 1, 2, 3, 4, 5, 9]),
            ("Olmecas y mayas", "person.3.fill", [10, 11, 12, 13, 18, 19, 20, 21]),
            ("Centros ceremoniales", "building.columns.fill", [14, 15, 16, 17, 23, 24, 25, 44]),
            ("Teotihuacán", "triangle.fill", [26, 27, 28, 29, 30, 31, 32, 33, 544]),
            ("De Tula a Aztlán", "bird.fill", [34, 37, 38, 40, 41, 596]),
            ("Tenochtitlan y los mexicas", "shield.fill", [42, 43, 45, 48, 50, 51, 52, 545]),
            ("Dioses", "sun.max.fill", [22, 53, 54, 55, 56, 57, 58, 59]),
            ("Palabras en náhuatl", "character.book.closed.fill", [35, 36, 39, 46, 47, 49, 60]),
            ("Vida cotidiana", "leaf.fill", [6, 7, 8, 61, 62, 63, 64, 73]),
            ("Purépechas, zapotecas y rarámuris", "figure.run", [65, 66, 67, 68, 69, 70, 71, 72, 597]),
        ]),
        Route(2, "Conquista y virreinato", .colonial, [
            ("La llegada de Cortés", "sailboat.fill", [74, 75, 77, 78, 79, 80]),
            ("La caída de Tenochtitlan", "shield.lefthalf.filled", [76, 81, 82, 83, 107, 108]),
            ("Virreyes y autoridades", "crown.fill", [84, 85, 86, 87, 88, 89, 109, 110]),
            ("Sociedad y leyes", "scroll.fill", [90, 91, 92, 96, 106, 546, 598, 599]),
            ("Economía y territorio", "map.fill", [93, 94, 95, 97, 98, 99, 100]),
            ("Letras novohispanas", "book.fill", [101, 102, 103, 104, 105]),
        ]),
        Route(3, "Independencia", .independence, [
            ("Conspiraciones y prensa", "newspaper.fill", [111, 112, 113, 114, 115]),
            ("El Grito de Dolores", "bell.fill", [116, 117, 118, 119, 126, 127, 600, 601]),
            ("Morelos y frases célebres", "quote.bubble.fill", [120, 121, 122, 123, 124, 125, 131]),
            ("Plan de Iguala y nueva nación", "flag.fill", [128, 129, 130, 132, 133, 134, 547, 548, 602, 603]),
        ]),
        Route(4, "Siglo XIX", .nineteenthCentury, [
            ("Guerras y pérdida de territorio", "flag.2.crossed.fill", [135, 136, 137, 138, 139, 140, 549, 568, 144, 604]),
            ("Niños Héroes y ciudades heroicas", "star.fill", [141, 142, 143, 160]),
            ("La Reforma", "scroll.fill", [145, 146, 150, 151, 569, 605, 606]),
            ("Benito Juárez", "person.fill", [147, 148, 149, 152, 153, 169]),
            ("Puebla y el Segundo Imperio", "crown.fill", [154, 155, 156, 157, 158, 159]),
            ("Porfirio Díaz", "hourglass", [161, 164, 165, 170, 171, 172, 550]),
            ("Modernización porfiriana", "tram.fill", [162, 163, 166, 167, 168, 173]),
        ]),
        Route(5, "Revolución", .revolution, [
            ("Madero y el inicio", "flame.fill", [174, 175, 176, 177, 178, 552]),
            ("Zapata y Villa", "person.2.fill", [179, 180, 181, 182, 183, 184, 185, 186]),
            ("La Decena Trágica", "bolt.fill", [187, 188, 189, 190, 199, 607]),
            ("Planes y caudillos", "scroll.fill", [191, 192, 193, 194, 551, 608]),
            ("Cultura revolucionaria", "music.note", [195, 196, 197, 198, 200, 201]),
        ]),
        Route(6, "México moderno", .modern, [
            ("Calles y el Maximato", "person.fill", [202, 203, 204, 205, 206, 207, 553]),
            ("Lázaro Cárdenas", "drop.fill", [208, 209, 210, 211, 212]),
            ("Presidentes e instituciones", "building.columns.fill", [213, 214, 215, 216, 217, 220, 221, 231, 232]),
            ("1968, Olimpiadas y Metro", "tram.fill", [222, 223, 224, 225, 226, 227]),
            ("Tratados internacionales", "globe.americas.fill", [228, 229, 230, 238, 239, 240, 241, 609, 610]),
            ("Sismos, torres y mundiales", "building.2.fill", [218, 219, 234, 235, 236, 237, 251]),
            ("Economía", "chart.line.uptrend.xyaxis", [233, 256, 257, 580, 581, 583]),
            ("Zapatismo y elecciones", "checkmark.square.fill", [242, 243, 244, 245, 246, 248]),
            ("Camino a la democracia", "person.3.fill", [554, 555, 571, 572, 573, 574, 575, 576]),
            ("México hoy", "mappin.and.ellipse", [247, 249, 250, 252, 253, 254, 255, 563]),
        ]),
        Route(7, "Constitución y gobierno", .constitution, [
            ("La Carta Magna", "book.closed.fill", [258, 259, 260, 261, 262, 263]),
            ("Artículos 1 al 8", "list.number", [264, 265, 266, 267, 268, 269, 270, 612]),
            ("Artículos 27 al 123", "doc.text.fill", [271, 272, 273, 274, 570, 586, 588, 613]),
            ("Poder Legislativo", "person.3.fill", [275, 276, 277, 278, 279, 280, 281, 589]),
            ("Poderes Ejecutivo y Judicial", "building.columns.fill", [282, 283, 284, 577, 587, 592, 594, 611]),
            ("Voto y relaciones exteriores", "globe.americas.fill", [285, 286, 287, 288, 289, 290, 291]),
            ("Derechos humanos", "hand.raised.fill", [578, 590, 591, 593, 595]),
        ]),
        Route(8, "Instituciones y educación", .institutions, [
            ("Instituciones del país", "building.2.fill", [292, 293, 294, 295, 579, 582, 584, 585, 614]),
            ("Universidades", "graduationcap.fill", [296, 297, 298, 299, 300, 301, 302, 303]),
            ("Sistema educativo", "pencil", [304, 305, 306, 307, 308, 309, 310]),
        ]),
        Route(9, "Símbolos patrios", .nationalSymbols, [
            ("El Himno Nacional", "music.note", [312, 313, 314, 315, 316, 521]),
            ("Bandera, escudo y emblemas", "flag.fill", [311, 317, 318, 319, 320, 321, 615]),
        ]),
        Route(10, "Geografía", .geography, [
            ("Territorio y población", "map.fill", [322, 323, 324, 325, 326, 562, 565, 566]),
            ("Estados y capitales", "mappin.and.ellipse", [330, 331, 332, 333, 334, 335, 336, 567]),
            ("Apodos de ciudades", "building.2.fill", [327, 328, 329, 337, 338, 339, 340]),
            ("Ríos, mares y penínsulas", "water.waves", [341, 342, 343, 344, 345, 351, 362]),
            ("Montañas y volcanes", "mountain.2.fill", [346, 347, 348, 349, 350, 352, 353]),
            ("Reservas, playas y comercio", "beach.umbrella.fill", [354, 355, 356, 357, 358, 359, 360, 361, 564]),
            ("Capitales del norte y el occidente", "mappin.and.ellipse", [617, 618, 619, 620, 621, 624, 628, 629, 634, 635, 636, 638, 642]),
            ("Capitales del centro y el sur", "mappin.circle.fill", [616, 622, 623, 625, 626, 627, 630, 631, 632, 633, 637, 639, 640, 641]),
        ]),
        Route(11, "Patrimonio UNESCO", .unesco, [
            ("La lista y las ciudades antiguas", "triangle.fill", [363, 364, 365, 366, 371, 378, 383, 389, 391, 643, 644]),
            ("Centros históricos", "building.columns.fill", [368, 372, 374, 375, 386, 387, 388, 390, 647]),
            ("Naturaleza y arte rupestre", "leaf.fill", [367, 369, 370, 384, 385, 392, 645, 646]),
            ("Arquitectura y caminos", "house.fill", [373, 376, 377, 379, 380, 381, 382, 648]),
        ]),
        Route(12, "Pueblos Mágicos", .magicTowns, [
            ("Qué son y pueblos del norte", "location.north.fill", [393, 396, 397, 398, 399, 394]),
            ("Pueblos del centro y sur", "sparkles", [395, 400, 401, 402, 403, 404, 405]),
        ]),
        Route(13, "Zonas arqueológicas", .archaeology, [
            ("Zonas del Golfo y el sur", "triangle.fill", [406, 407, 408, 413, 414, 415]),
            ("Centro, norte y monumentos", "building.columns.fill", [409, 410, 411, 412, 416, 417, 418]),
        ]),
        Route(14, "Gastronomía", .gastronomy, [
            ("Maíz y antojitos", "fork.knife", [419, 420, 421, 422, 423]),
            ("Platillos regionales", "frying.pan.fill", [424, 425, 426, 427, 428, 429, 430]),
            ("Quesos, fondas y mercados", "basket.fill", [431, 432, 433, 434, 435, 436, 437, 438]),
            ("Dulces y pan", "birthday.cake.fill", [439, 440, 441, 442, 443]),
            ("Bebidas, insectos y frutos", "wineglass.fill", [444, 445, 446, 447, 448, 449, 450, 451, 452]),
        ]),
        Route(15, "Cultura y artes", .culture, [
            ("Época de Oro del cine", "film.fill", [453, 456, 457, 458, 459, 460, 461, 462, 463]),
            ("Cine y televisión", "tv.fill", [454, 455, 464, 465, 466, 467, 468, 469, 470, 471]),
            ("Letras mexicanas", "book.fill", [472, 473, 474, 475, 476, 477, 478, 479, 480]),
            ("Lenguas, premios y movimientos", "quote.bubble.fill", [510, 511, 512, 522, 523, 556, 558, 561]),
            ("Música", "guitars.fill", [481, 482, 483, 485, 486, 487, 489, 490, 557]),
            ("Danzas y bailes", "figure.dance", [484, 488, 491, 492, 493, 494, 495, 496, 497]),
            ("Muralismo y pintura", "paintpalette.fill", [498, 499, 500, 501, 502, 503, 504, 505, 559]),
            ("Escultura y arquitectura", "building.fill", [506, 507, 508, 509, 560]),
            ("Fiestas y tradiciones", "party.popper.fill", [513, 514, 515, 516, 517, 518, 519, 520, 649]),
        ]),
        Route(16, "Deportes y personajes", .sports, [
            ("Boxeo y futbol", "figure.boxing", [524, 525, 526, 527, 528, 529]),
            ("Olímpicos, récords y coronas", "medal.fill", [530, 531, 532, 533, 534, 535, 536]),
            ("Ciencia, Nobel y espacio", "atom", [537, 538, 539, 540, 541, 542, 543]),
        ]),
    ]
}

/// Lesson in progress. Stored in Clerk to resume it later or on another device.
/// Never nil in the metadata: Clerk merges fields, so an omitted key wouldn't be erased.
nonisolated struct Lesson: Codable, Equatable, Sendable {
    /// Step; 0 if there is no lesson in progress.
    var s = 0
    /// Questions left in the first round.
    var p: [Int] = []
    /// Missed questions that repeat at the end until answered correctly.
    var f: [Int] = []
    /// Total number of questions.
    var t = 0
    /// How many were missed in the first round.
    var m = 0

    var currentQuestion: Int? { p.first ?? f.first }
    var isRetrying: Bool { p.isEmpty && !f.isEmpty }
    var isFinished: Bool { p.isEmpty && f.isEmpty }
    var fractionCompleted: Double { t == 0 ? 0 : Double(t - p.count - f.count) / Double(t) }

    mutating func recordAnswer(isCorrect: Bool) {
        if !p.isEmpty {
            let n = p.removeFirst()
            if !isCorrect { f.append(n); m += 1 }
        } else if !f.isEmpty {
            let n = f.removeFirst()
            if !isCorrect { f.append(n) }
        }
    }
}

nonisolated extension StudyProgress {
    /// The first unfinished step; nil when every route is complete.
    var currentStep: Step? { Routes.steps.first { !completedSteps.contains($0.id) } }

    func isAvailable(_ step: Step) -> Bool { completedSteps.contains(step.id) || step.id == currentStep?.id }

    /// Resumes the lesson in progress or builds a new one.
    func lesson(for step: Step) -> Lesson {
        if lesson.s == step.id, !lesson.isFinished,
           (lesson.p + lesson.f).allSatisfy({ QuestionBank.question($0) != nil }) { return lesson }
        var questions = step.questions.shuffled()
        if step.isReview, let route = Routes.route(for: step.id) {
            // First all the route's mistakes; if there are few, filled with the least mastered questions.
            questions = route.questions.filter(mistakes.contains).shuffled()
            let remaining = route.questions.filter { !mistakes.contains($0) }.shuffled()
                .sorted { masteryLevels[$0] < masteryLevels[$1] }
            questions += remaining.prefix(max(0, Route.minimumReviewCount - questions.count))
        }
        return Lesson(s: step.id, p: questions, t: questions.count)
    }

    /// Saves a route answer and the state of the lesson after it.
    mutating func recordAnswer(_ n: Int, isCorrect: Bool, in step: Step, resulting: Lesson, now: Date = .now) {
        if let route = Routes.route(for: step.id), !completedSteps.contains(route.reviewStepID) {
            if !isCorrect {
                if !mistakes.contains(n) { mistakes.append(n) }
            } else if step.isReview {
                mistakes.removeAll { $0 == n }
            }
        }
        // Repeating a finished step doesn't overwrite the pending lesson.
        if !completedSteps.contains(step.id) {
            if resulting.isFinished {
                completedSteps = (completedSteps + [step.id]).sorted()
                lesson = Lesson()
            } else {
                lesson = resulting
            }
        }
        recordAnswer(n, isCorrect: isCorrect, now: now)
    }

    /// Merges the route progress of two devices.
    mutating func mergeRoutes(_ a: StudyProgress, _ b: StudyProgress) {
        completedSteps = Array(Set(a.completedSteps + b.completedSteps)).sorted()
        mistakes = Array(Set(a.mistakes + b.mistakes)).sorted().filter { n in
            guard let route = Routes.route(forQuestion: n) else { return false }
            return !completedSteps.contains(route.reviewStepID)
        }
        if completedSteps.contains(lesson.s) { lesson = Lesson() }
    }
}
