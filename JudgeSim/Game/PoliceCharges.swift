import Foundation

/// When an officer is involved and the case says what the defendant did, an indictment charges each act: the flight, the
/// reckless driving, the children in the car, the officer who was dragged, the license that was already suspended. A count is
/// added only when the case's own summary states the act.
enum PoliceCharges {
    struct Extra {
        let lawID: String
        let specification: String
        let delta: Int
    }

    private static func has(_ text: String, _ pattern: String) -> Bool {
        text.range(of: pattern, options: .regularExpression) != nil
    }

    static func extras(text: String, existing: Set<String>) -> [Extra] {
        let t = text.lowercased()
        guard has(t, #"\b(officer|deputy|deputies|trooper|troopers|police|patrol|cruiser)\b"#) else { return [] }
        var out: [Extra] = []
        func add(_ law: String, _ spec: String, _ delta: Int = 1) {
            guard !existing.contains(law), !out.contains(where: { $0.lawID == law }) else { return }
            out.append(Extra(lawID: law, specification: spec, delta: delta))
        }
        let fleeing = existing.contains("fleeing")
        let resistingCase = fleeing || existing.contains("resisting")

        // Fleeing in a car is also resisting the officer who tried to stop it.
        if fleeing {
            add("resisting", "Resisted, delayed and obstructed an officer who was lawfully trying to stop {D.him}, by driving away, on or about {DATE}.")
            if has(t, #"\b(6[5-9]|[7-9][0-9]|1[0-9][0-9]) ?(mph|miles per hour)|ran (a|the|two|three|several) (stop|red|light|sign)|red light|stop sign|wrong way|through (a|the|two|three) (neighborhood|yard|lot|intersection)|reckless"#) {
                add("recklessDriving", "Drove recklessly, with no regard for the safety of others, while officers were chasing {D.him}, on or about {DATE}.")
            }
            if has(t, #"\b(child|children|kids|toddler|baby|infant)\b"#) && has(t, #"in the (back|car|truck|vehicle|seat)|in the back seat|with (a |two |three |an )?(child|children|kids|toddler|baby|infant)"#) {
                add("childAbuseMisd", "Created a substantial risk of physical injury to a child riding in the vehicle by fleeing officers at high speed, on or about {DATE}.", 0)
            }
            if has(t, #"license (was |had been |is )?(suspended|revoked)|suspended license|revoked license|no (valid )?(driver'?s )?license"#) {
                add("dwlr", "Drove on a public street on or about {DATE} while {D.his} license was suspended or revoked.", 0)
            }
        }
        // An officer who was dragged, struck or rammed.
        if resistingCase && has(t, #"dragged (the |a |an )?(deputy|officer|trooper)|(struck|hit|rammed|bumped) (the |a |an )?(deputy|officer|trooper|cruiser|patrol car)|deputy was dragged|officer was dragged|trooper was dragged"#) {
            add("assaultLEO", "Assaulted a deputy, a law enforcement officer performing official duties, inflicting physical injury while the officer was trying to stop {D.him}, on or about {DATE}.", 1)
        }
        // A stolen vehicle driven away from the police.
        if has(t, #"stole (a|an|the) (car|truck|bus|van|suv|vehicle|motorcycle)|stolen (car|truck|bus|van|suv|vehicle|motorcycle)"#)
            && has(t, #"fled|flee|chase|sped away|ran from|took off|led (the )?(officers|deputies|police)"#) {
            add("possStolen", "Possessed a stolen motor vehicle, knowing or having reasonable grounds to believe it had been stolen, on or about {DATE}.", 1)
        }
        return out
    }
}
