#!/usr/bin/env bash
# Run from anywhere with Godot 4.7.2 on PATH. Use QA_STRESS=1 for a wider sweep.
set -euo pipefail
cd "$(dirname "$0")/.."
godot="${GODOT:-godot}"
logs="${QA_LOGS:-$PWD/artifacts/qa}"
mkdir -p "$logs"
run_test() {
    local label="$1" marker="$2"
    shift 2
    local logfile="$logs/$label.log"
    # Avoid treating “10 failed” as a passing “0 failed” summary.
    local summary="(^|[^0-9])${marker}([^0-9]|$)"
    if ! "$godot" --headless --audio-driver Dummy "$@" >"$logfile" 2>&1 ||
       grep -Eq '(ERROR:|SCRIPT ERROR|Assertion failed|Parse Error)' "$logfile" ||
       ! grep -Eq "$summary" "$logfile"; then
        echo "FAILED $label" >&2
        tail -60 "$logfile" >&2
        exit 1
    fi
    grep -E "$summary" "$logfile" | tail -1
}
run_test import "Godot Engine" --import
for scene in smoke_play compile inlays rare_trade ruin_keepers inlay_map inlay_book planet_sky sky_meter replay_service remains gate_ceremony gate_stage gate_pressure reef_stage support_dive life_support_ui reef_book reef_gun reef_kelp reef_kiln reef_city reef_king reef_nest bubble_boundaries biosphere wild_root wild_shoal wild_drift wild_crown wild_tasting convoy_bento rail_recovery fall_chime echo_path convoy_ticket convoy_dinner beacon_run tow_run intercept_run express_winch chapter_book chapter_rays tide_chapter canopy_chapter forge_chapter vault_chapter trench_chapter abyss_trials hidden_cache elite_curve planet_stories market_tips shift_pace journey_test depth_events deep_chef deep_hunt_test field_build_test planet_laws crew_rescue shore_receipt_test sky_cache_test story_diversity \
        play_clock_test shore_test shore_walk district_campaign hearth_access hearth_fight district_art district_duel district_sites_test district_foes research_test rhythm_test voyage_options route_event_test freight_test pad_test regulars_test service_style_test style_ui_test regular_comic_test planet_routes_test planet_fauna_test planet_salvo_test planet_sites_test kit_test regional_meals_test medal_rules local_meals_test weather_service_test hound_test flight_test wyrm_orbit plant_decay_test motion_test volley_test difficulty_test air_test bazaar_test collapse_test gem_test ruin_finish grove_test rockfall_test jet_test ammo_test drill_test impact_test breach_test cascade_test hud_test immersion_test progression_test deep_run protection_test rare_meal_test \
        shuttle_test arsenal_test combat_lab_test elite_test hunt_contract flora_test continent_art \
        continental_encounters core_test expedition_test dinner_test audio_test orbit_test \
        notebook_test robot_test equipment_test banner_test satchel_test hangar_test \
        climate_test hulls_test service_ui_test terrain_beast_test tether_test \
        life_test sites_walk physics_dive map_ui opening_test chart_ui \
        wyrm_test warden_patterns warden_test warden_routes voyage_test endless_campaign long_voyage_test story_campaign; do
    marker="0 failed"
    case "$scene" in
        combat_lab_test) marker="failed=0";;
        flora_test|continent_art) marker="0 failures";;
        protection_test|rare_meal_test|shuttle_test|dinner_test|satchel_test|hulls_test|banner_test|service_ui_test) marker="0 errors";;
    esac
    run_test "$scene" "$marker" --fixed-fps 60 "res://tests/$scene.tscn"
done
run_test supplies "0 failed" --fixed-fps 60 res://tests/support_trials.tscn -- --quick
run_test tidal_hearth "0 failed" --fixed-fps 60 res://tests/hearth_fight.tscn -- --district=5
run_test lava_path "0 failed" --fixed-fps 60 res://tests/cascade_test.tscn -- --lava
run_test amber_path "0 errors" --fixed-fps 60 res://tests/protection_test.tscn -- --amber
run_test voyage_no_bombs "0 failed" --fixed-fps 60 res://tests/voyage_test.tscn -- --no-bombs
run_test cast "Cast passed" --script res://tests/cast_check.gd
for script in guide_test workshop_test physics_test sites_test life_world ledge_check dive_lighting_test \
        undersky_test undersky_visibility seams_test horizon_test hd_art_test; do
    marker="0 failed"
    case "$script" in
        undersky_test|undersky_visibility|ledge_check) marker="0 failures";;
    esac
    run_test "$script" "$marker" --fixed-fps 60 --script "res://tests/$script.gd"
done
if [[ "${QA_STRESS:-0}" == 1 ]]; then
    run_test support_trials "0 failed" --fixed-fps 60 res://tests/support_trials.tscn
    run_test defender_51 "0 failed" --fixed-fps 60 res://tests/gate_endurance.tscn -- --seed=51 --resume
    run_test reef_42 "0 failed" --fixed-fps 60 res://tests/story_campaign.tscn -- --chapters --convoy --crossroads --wilds --reef
    run_test reef_return "0 failed" --fixed-fps 60 res://tests/reef_nest.tscn -- --retreat
    run_test ecology_42 "0 failed" --fixed-fps 60 res://tests/story_campaign.tscn -- --chapters --convoy --crossroads --wilds
    run_test crossroads_42 "0 failed" --fixed-fps 60 res://tests/story_campaign.tscn -- --chapters --convoy --crossroads
    run_test crossroads_51 "0 failed" --fixed-fps 60 res://tests/convoy_watch.tscn -- --planet=51 --chapters --convoy --crossroads
    run_test echo_recovery "0 failed" --fixed-fps 60 res://tests/echo_path.tscn -- --recovery
    run_test train_42 "0 failed" --fixed-fps 60 res://tests/story_campaign.tscn -- --chapters --convoy
    run_test train_51 "0 failed" --fixed-fps 60 res://tests/convoy_watch.tscn -- --planet=51
    run_test eight_sites "0 failed" --fixed-fps 60 res://tests/story_campaign.tscn -- --chapters
    run_test planet_clock "0 failed" --fixed-fps 60 res://tests/planet_clock.tscn -- --sizes
    run_test campaign_clock "0 failed" --fixed-fps 60 res://tests/campaign_clock.tscn -- --set=dash
    run_test stories_walk "0 failed" --fixed-fps 60 res://tests/planet_stories_walk.tscn
    run_test stories_paths "0 failed" --fixed-fps 60 res://tests/planet_stories.tscn -- --routes
    run_test epilogue "0 failed" --fixed-fps 60 res://tests/planet_stories_epilogue.tscn -- 1008,0
    run_test treasure_sites "0 failed" --fixed-fps 60 res://tests/hidden_cache.tscn -- --sweep
    run_test kitchen_route "0 failed" --fixed-fps 60 res://tests/story_campaign.tscn -- --kitchen-route
    run_test relic_route "0 failed" --fixed-fps 60 res://tests/story_campaign.tscn -- --relic-route
    run_test event_variants "0 failed" --fixed-fps 60 res://tests/depth_events.tscn -- --native
    run_test hunt_sites "0 failed" --fixed-fps 60 res://tests/deep_hunt_test.tscn -- --sweep
    run_test law_paths "0 failed" --fixed-fps 60 res://tests/planet_laws.tscn -- --paths
    for planet in 51 46 56; do
        run_test "stoves_$planet" "0 failed" --fixed-fps 60 res://tests/hearth_access.tscn -- "--planet=$planet"
    done
    run_test continent_terrain "0 failures" --script res://tests/continent_terrain.gd -- --stress
    run_test caverns "0 errors" --script res://tests/caverns.gd -- --stress
    seeds=()
    for number in {100..129}; do seeds+=("--seed=$number"); done
    run_test voyages "0 failed" --fixed-fps 60 res://tests/voyage_test.tscn -- "${seeds[@]}"
else
    run_test continent_terrain "0 failures" --script res://tests/continent_terrain.gd
    run_test caverns "0 errors" --script res://tests/caverns.gd
fi
printf 'QA OK   %s\n' "$logs"
