use bevy::app::{App, Startup};
use hakari as _;

fn main() {
    App::default()
        .add_systems(Startup, || println!("droddyrox"))
        .run();
}
