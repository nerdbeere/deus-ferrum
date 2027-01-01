//! Prints all units, commanders and abilities with their numbers as JSON, for the website:
//! cargo run -p hb-sim --example catalog

use hb_sim::catalog::{Fact, commander_facts, effect_radius, unit_facts};
use hb_sim::{
    Ability, Aim, Flight, Kind, MAX_LEVEL, MAX_RANKS, Progress, TeamRule, WORKS, Weapon, crew,
    max_tier, upgrade_price, withstands_abilities,
};
use serde_json::{Value, json};

/// Without the digits that only come from the conversion.
fn number(value: f32) -> f64 {
    (value as f64 * 1e4).round() / 1e4
}

fn facts(facts: &[Fact]) -> Value {
    let list = facts.iter().map(|fact| {
        json!({
            "name": fact.name,
            "value": number(fact.value),
            "unit": fact.unit,
            "grows": fact.grows,
        })
    });
    list.collect()
}

fn weapon(weapon: &Weapon) -> Value {
    let (flight, speed) = match weapon.flight {
        Flight::Beam => ("beam", 0.0),
        Flight::Bullet(speed) => ("bullet", speed),
        Flight::Rocket(speed) => ("rocket", speed),
        Flight::Homing(speed) => ("homing", speed),
        Flight::Arc(speed) => ("arc", speed),
    };
    json!({
        "range": number(weapon.range),
        "min_range": number(weapon.min_range),
        "reload": number(weapon.reload),
        "damage": number(weapon.damage),
        "against_light": number(weapon.against_light),
        "splash": number(weapon.splash),
        "flight": flight,
        "shot_speed": number(speed),
    })
}

fn abilities(kind: Kind) -> Value {
    let Some(all) = commander_facts(kind) else {
        return Value::Null;
    };
    let list = Ability::of(kind).into_iter().zip(&all[2..]);
    let list = list.map(|(ability, own)| {
        let aim = match ability.aim() {
            Aim::Line => "line",
            Aim::Dash => "dash",
            Aim::Around => "around",
            Aim::Area => "area",
            Aim::Leap => "leap",
        };
        json!({
            "aim": aim,
            "cooldown": number(ability.cooldown()),
            "range": number(ability.range()),
            "radius": effect_radius(ability).map(number),
            "facts": facts(own),
        })
    });
    json!({
        "attack": facts(all[0]),
        "passive": facts(all[1]),
        "abilities": list.collect::<Value>(),
    })
}

/// What works add to a wave with every level, and what the levels cost if nothing else is
/// upgraded.
fn works(kind: Kind) -> Value {
    if !WORKS.contains(&kind) {
        return Value::Null;
    }
    let names = |wave| -> Vec<String> {
        let crew = crew(kind, wave).iter();
        crew.map(|unit| format!("{unit:?}")).collect()
    };
    let prices = (0..max_tier(kind)).map(|tier| upgrade_price(kind, tier, tier as usize));
    json!({
        "crews": [names(0), names(1), names(2)],
        "prices": prices.collect::<Vec<_>>(),
    })
}

fn unit(kind: Kind) -> Value {
    let stats = kind.stats();
    let cost = kind.structure().or(kind.production());
    json!({
        "id": format!("{kind:?}"),
        "is_commander": kind.is_commander(),
        "is_mobile": kind.is_mobile(),
        "is_light": kind.is_light(),
        "flies": kind.flies(),
        "hits_air": kind.hits_air(),
        "withstands_abilities": withstands_abilities(kind),
        "health": number(stats.health),
        "speed": number(stats.speed),
        "radius": number(stats.radius),
        "height": number(stats.height),
        "mass": number(stats.mass),
        "sight": number(stats.sight),
        "radar": number(stats.radar),
        "metal": cost.map(|cost| number(cost.metal)),
        "seconds": cost.map(|cost| number(cost.seconds)),
        "wreck": number(kind.wreck_metal()),
        "weapon": stats.weapon.as_ref().map(weapon),
        "facts": facts(unit_facts(kind)),
        "works": works(kind),
        "reclaim": kind.is_commander().then(|| number(hb_sim::reclaim_radius(kind))),
        "team_rule": kind.is_commander().then(|| {
            let rule = TeamRule::of(kind);
            [number(rule.dealt), number(rule.taken)]
        }),
        "commander": abilities(kind),
    })
}

fn main() {
    let levels = (1..=MAX_LEVEL).map(|level| {
        let progress = Progress {
            level,
            ..Progress::default()
        };
        json!({ "health": number(progress.health()), "damage": number(progress.damage()) })
    });
    let ranks = (1..=MAX_RANKS[0]).map(|rank| {
        let progress = Progress {
            ranks: [rank; 4],
            ..Progress::default()
        };
        json!({ "power": number(progress.power(0)), "cooldown": number(progress.cooldown(0)) })
    });
    let catalog = json!({
        "version": env!("CARGO_PKG_VERSION"),
        "levels": levels.collect::<Value>(),
        "ranks": ranks.collect::<Value>(),
        "max_ranks": MAX_RANKS,
        "ultimate_levels": hb_sim::ULTIMATE_LEVELS,
        "against_waves": number(hb_sim::AGAINST_WAVES),
        "regeneration": number(hb_sim::COMMANDER_REGENERATION),
        "units": Kind::ALL.map(unit),
    });
    println!("{catalog:#}");
}
