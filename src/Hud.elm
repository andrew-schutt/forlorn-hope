module Hud exposing (Context, Messages, title, view)

{-| The side panel beside the board while a level is played: the level's
name and briefing, the status line, budget and keep, the unit and deploy
buttons, the queue of orders not yet on the field, the commander's
abilities, the defenders, the assault controls,
and what the hovered tile holds. It has no game rules: it reads the game and sends `Messages`.
-}

import Aim exposing (Aim(..))
import FrameReadout exposing (FrameReadout)
import Game exposing (Game, Outcome(..), Progress(..), Status(..))
import Game.Battle as Battle
import Game.Board exposing (Tile)
import Game.Campaign as Campaign exposing (Campaign)
import Game.Clock as Clock exposing (Clock)
import Game.Command as Command exposing (Command)
import Game.Hp as Hp
import Game.Lane as Lane exposing (Lane)
import Game.Level as Level exposing (Level)
import Game.Ticks as Ticks
import Game.Tower as Tower
import Game.Unit as Unit exposing (UnitKind)
import Html exposing (Html)
import Html.Attributes
import Html.Events
import Render.Layout as Layout
import UnitChoice exposing (UnitChoice)
import UnitText


{-| What the panel's buttons send: one message for each thing the player
can ask for. `Main` fills it with its own `Msg`s.
-}
type alias Messages msg =
    { selectUnitType : UnitKind -> msg
    , deployToLane : Lane -> msg
    , startAssault : msg
    , pause : msg
    , resume : msg
    , changeSpeed : Clock.Speed -> msg
    , restart : msg
    , returnToLevelSelect : msg
    , openArmory : msg
    , chooseLevel : Level -> msg
    , toggleFrameTimeReadout : msg
    , aimCommand : Command -> msg
    , takeBackOrder : Int -> Battle.Order -> msg
    , holdEntry : Lane -> msg
    , openEntry : Lane -> msg
    , chargeEntry : Lane -> msg
    , markTower : Tile -> msg
    }


{-| What the panel shows: the game, the clock that runs it, the unit the
deploy buttons send, the tile under the mouse, the campaign (for the next
level after a win, and the goals reached), whether the dev-only frame-time button shows, the
frame-time readout, and where the panel sits (beside the board at a set
width, or below it at the window's full width).
-}
type alias Context =
    { game : Game
    , clock : Clock
    , unitChoice : UnitChoice
    , hoveredTile : Maybe Tile
    , campaign : Campaign
    , devControls : Bool
    , frameReadout : FrameReadout
    , aim : Aim
    , arrangement : Layout.Arrangement
    }


title : Html msg
title =
    Html.h1 [] [ Html.text "Forlorn Hope" ]


view : Messages msg -> Context -> Html msg
view messages context =
    Html.section
        (Html.Attributes.class "hud" :: panelWidth context.arrangement)
        [ title
        , Html.h2 [] [ Html.text (Level.name (Game.level context.game)) ]
        , Html.p [ Html.Attributes.class "briefing" ] [ Html.text (Level.briefing (Game.level context.game)) ]
        , -- A live region: screen readers announce each change (it changes
          -- only when the game's phase or the clock's state does).
          Html.p
            [ Html.Attributes.class "status"
            , Html.Attributes.attribute "role" "status"
            , Html.Attributes.attribute "aria-live" "polite"
            ]
            [ Html.text (statusText context) ]
        , viewGoals context
        , viewStats context.game
        , viewUnitsAndLanes messages context
        , viewQueue messages context.game
        , Html.p [ Html.Attributes.class "unit-description" ] [ Html.text (unitText (UnitChoice.selected context.unitChoice) context.game) ]
        , viewCommands messages context
        , viewDefenders (Game.level context.game)
        , Html.div [ Html.Attributes.class "footer" ]
            [ viewControls messages context
            , -- Last in the panel, so when it grows (a long tower description
              -- wraps to two or three lines) it pushes nothing down: the Phase 8
              -- player review saw it push Pause and Restart down mid-battle.
              -- The footer is kept in view when the panel is too full.
              Html.p [ Html.Attributes.class "hover-line" ]
                [ case context.hoveredTile |> Maybe.andThen (hoverText context.game) of
                    Just text ->
                        Html.span [ Html.Attributes.class "hover-info" ] [ Html.text text ]

                    Nothing ->
                        Html.text ""
                ]
            ]
        ]


panelWidth : Layout.Arrangement -> List (Html.Attribute msg)
panelWidth arrangement =
    case arrangement of
        Layout.PanelBeside width ->
            [ Html.Attributes.style "width" (String.fromInt width ++ "px") ]

        Layout.BoardAbove _ ->
            []


{-| What the level pays renown for, marked ◆ once reached in any victory and ◇ until then, like
the list of levels (so a mark is never about the run so far):
winning, budget left and survivors.
-}
viewGoals : Context -> Html msg
viewGoals { game, campaign } =
    let
        level : Level
        level =
            Game.level game

        reached : Campaign.GoalsReached
        reached =
            Campaign.goalsReached level campaign

        goal : ( Bool, String ) -> Html msg
        goal ( done, text ) =
            if done then
                Html.span [ Html.Attributes.class "goal reached" ] [ Html.text ("◆ " ++ text) ]

            else
                Html.span [ Html.Attributes.class "goal" ] [ Html.text ("◇ " ++ text) ]
    in
    Html.p [ Html.Attributes.class "goals", Html.Attributes.title "◆ is earned already, in this or an earlier victory; ◇ is not. Each pays 1 renown, once. They can be reached in different victories. Orders still waiting count as budget left." ]
        (Html.span [] [ Html.text "Renown:" ]
            :: List.map goal
                [ ( Campaign.standing level campaign == Just Campaign.Won, "winning" )
                , ( reached.budgetLeft, String.fromInt (Level.goals level).budgetLeft ++ " budget left" )
                , ( reached.survivors, String.fromInt (Level.goals level).survivors ++ " survivors" )
                ]
        )


{-| The row of numbers: money, the keep, the wave, the reserve, the gates,
and how many units are ordered or fighting.
-}
viewStats : Game -> Html msg
viewStats game =
    let
        stat : String -> Html msg
        stat text =
            Html.p [ Html.Attributes.class "stat" ] [ Html.text text ]
    in
    Html.div [ Html.Attributes.class "row" ]
        [ stat ("Budget: " ++ String.fromInt (budgetShown game))
        , stat ("Keep HP: " ++ String.fromInt (Game.keepHp game))
        , if Game.waveCount game > 1 then
            stat ("Wave " ++ String.fromInt (Game.wave game) ++ " of " ++ String.fromInt (Game.waveCount game))

          else
            Html.text ""
        , case Game.reserveTarget game of
            Just target ->
                stat ("Reserve heads for: " ++ targetName target)

            Nothing ->
                Html.text ""
        , viewGates game
        , case Game.status game of
            Planning ->
                viewOrderCount game

            BetweenWaves ->
                viewOrderCount game

            Assault _ ->
                viewBattleCounts game

            Over _ ->
                viewBattleCounts game
        ]


{-| The budget to spend, or after a victory what was saved, so it agrees with
the victory text.
-}
budgetShown : Game -> Int
budgetShown game =
    case Game.status game of
        Over Victory ->
            Game.savings game

        Over Defeat ->
            Game.budget game

        Planning ->
            Game.budget game

        BetweenWaves ->
            Game.budget game

        Assault _ ->
            Game.budget game


{-| What the unit does, its numbers in this game, and its training.
-}
unitText : UnitKind -> Game -> String
unitText kind game =
    UnitText.summary (Game.unitStats kind game) ++ UnitText.trainedIn (Game.unitUpgrades kind game)


viewOrderCount : Game -> Html msg
viewOrderCount game =
    Html.p [] [ Html.text (String.fromInt (List.length (Game.waiting game)) ++ " ordered") ]


{-| Which unit to send, and where to.
-}
viewUnitsAndLanes : Messages msg -> Context -> Html msg
viewUnitsAndLanes messages { game, unitChoice } =
    let
        selected : UnitKind
        selected =
            UnitChoice.selected unitChoice
    in
    Html.div [ Html.Attributes.class "row" ]
        [ Html.div [ Html.Attributes.class "group" ]
            (Html.span [] [ Html.text "Unit:" ] :: List.map (unitButton messages game selected) (Level.units (Game.level game)))
        , Html.div [ Html.Attributes.class "group" ]
            (Html.span [] [ Html.text "Send to:" ] :: List.map (viewEntry messages selected game) (Level.lanes (Game.level game)))
        ]


{-| The assault's controls. Kept in view at the panel's bottom when the
panel has to scroll (style.css), so a long queue can't hide Start assault.
-}
viewControls : Messages msg -> Context -> Html msg
viewControls messages context =
    Html.div [ Html.Attributes.class "row controls" ]
        [ viewNextStep messages context
        , viewPause messages context
        , viewSpeed messages context
        , Html.button [ Html.Events.onClick messages.restart ] [ Html.text "Restart" ]
        , viewArmoryButton messages context
        , Html.button [ Html.Events.onClick messages.returnToLevelSelect ] [ Html.text "Back to levels" ]
        , viewFrameTimeButton messages context
        , case FrameReadout.summary context.frameReadout of
            Just text ->
                Html.p [ Html.Attributes.class "readout" ] [ Html.text text ]

            Nothing ->
                Html.text ""
        ]


{-| The button that moves the game on: start the assault or the next wave,
or, after a win, go to the next level.
-}
viewNextStep : Messages msg -> Context -> Html msg
viewNextStep messages { game, campaign } =
    case Game.status game of
        Planning ->
            Html.button [ Html.Attributes.class "primary", Html.Events.onClick messages.startAssault ] [ Html.text "Start assault" ]

        BetweenWaves ->
            Html.button [ Html.Attributes.class "primary", Html.Events.onClick messages.startAssault ] [ Html.text ("Start wave " ++ String.fromInt (Game.wave game)) ]

        Over Victory ->
            -- The next level, if it can be played. (With the dev
            -- server's ?level=, a locked level can be won without
            -- unlocking the one after it.) After the last level,
            -- the campaign is won.
            case Campaign.next (Game.level game) campaign of
                Just nextLevel ->
                    if Campaign.canPlay nextLevel campaign then
                        Html.button [ Html.Attributes.class "primary", Html.Events.onClick (messages.chooseLevel nextLevel) ]
                            [ Html.text ("Next level: " ++ Level.name nextLevel) ]

                    else
                        Html.text ""

                Nothing ->
                    Html.p [ Html.Attributes.class "campaign-won" ] [ Html.text "That was the last level: you have won every level." ]

        Assault _ ->
            Html.text ""

        Over Defeat ->
            Html.text ""


{-| Once the game is over, the way to the armory, if some training can be
paid for. Never before: training is between levels.
-}
viewArmoryButton : Messages msg -> Context -> Html msg
viewArmoryButton messages { game, campaign } =
    case Game.status game of
        Over _ ->
            if Campaign.canTrainMore campaign then
                Html.button [ Html.Events.onClick messages.openArmory ]
                    [ Html.text ("Armory (" ++ String.fromInt (Campaign.renown campaign).left ++ " renown)") ]

            else
                Html.text ""

        Planning ->
            Html.text ""

        BetweenWaves ->
            Html.text ""

        Assault _ ->
            Html.text ""


viewPause : Messages msg -> Context -> Html msg
viewPause messages { game, clock } =
    if Clock.isPaused clock then
        Html.button [ Html.Attributes.class "primary", Html.Events.onClick messages.resume ] [ Html.text "Resume" ]

    else if Game.isInAssault game then
        Html.button [ Html.Events.onClick messages.pause ] [ Html.text "Pause" ]

    else
        Html.text ""


viewSpeed : Messages msg -> Context -> Html msg
viewSpeed messages { game, clock } =
    if Game.isInAssault game then
        case Clock.speed clock of
            Clock.Normal ->
                Html.button [ Html.Events.onClick (messages.changeSpeed Clock.Double) ] [ Html.text "Speed up (2×)" ]

            Clock.Double ->
                Html.button [ Html.Events.onClick (messages.changeSpeed Clock.Normal) ] [ Html.text "Slow down (1×)" ]

    else
        Html.text ""


viewFrameTimeButton : Messages msg -> Context -> Html msg
viewFrameTimeButton messages { devControls, frameReadout } =
    if devControls then
        Html.button [ Html.Events.onClick messages.toggleFrameTimeReadout ]
            [ Html.text
                (case FrameReadout.summary frameReadout of
                    Just _ ->
                        "Hide frame time (F)"

                    Nothing ->
                        "Show frame time (F)"
                )
            ]

    else
        Html.text ""


{-| The orders not yet on the field, in order: each run of the same unit
on the same lane as one entry ("2 × Ram → North"; just "2 × Ram" on a
level with one lane), with a button that takes back the run's last
order. Nothing when nothing waits.
-}
viewQueue : Messages msg -> Game -> Html msg
viewQueue messages game =
    let
        -- Once the game is over, orders still waiting can neither enter
        -- nor be taken back, so the queue goes.
        showing : Bool
        showing =
            case Game.status game of
                Over _ ->
                    False

                Planning ->
                    True

                BetweenWaves ->
                    True

                Assault _ ->
                    True

        allRuns : List Run
        allRuns =
            if showing then
                runsOf (Game.queue game)

            else
                []
    in
    case allRuns of
        [] ->
            Html.text ""

        runs ->
            Html.div [ Html.Attributes.class "queue" ]
                (Html.span [] [ Html.text "Queue:" ] :: List.map (viewRun messages (List.length (Level.lanes (Game.level game)) > 1)) runs)


{-| A run of orders: the order, how many in a row, and the place in the
queue of its last one, and whether they are held at their entry.
-}
type alias Run =
    { order : Battle.Order, count : Int, last : Int, held : Bool }


runsOf : List { place : Int, order : Battle.Order, held : Bool } -> List Run
runsOf queued =
    let
        add : { place : Int, order : Battle.Order, held : Bool } -> List Run -> List Run
        add { place, order, held } sofar =
            case sofar of
                run :: earlier ->
                    if run.order == order && run.held == held then
                        { run | count = run.count + 1, last = place } :: earlier

                    else
                        { order = order, count = 1, last = place, held = held } :: sofar

                [] ->
                    [ { order = order, count = 1, last = place, held = held } ]
    in
    List.foldl add [] queued |> List.reverse


viewRun : Messages msg -> Bool -> Run -> Html msg
viewRun messages namingLanes run =
    let
        name : String
        name =
            (Unit.stats run.order.kind).name
    in
    Html.span [ Html.Attributes.class "queue-run" ]
        [ Html.text
            (String.fromInt run.count
                ++ " × "
                ++ name
                ++ (if namingLanes then
                        " → " ++ Lane.name run.order.lane

                    else
                        ""
                   )
                ++ (if run.held then
                        ", held"

                    else
                        ""
                   )
            )
        , Html.button
            [ Html.Events.onClick (messages.takeBackOrder run.last run.order)
            , Html.Attributes.attribute "aria-label"
                ("Take back one "
                    ++ name
                    ++ (if namingLanes then
                            " from " ++ Lane.name run.order.lane

                        else
                            ""
                       )
                )
            , Html.Attributes.title "Take back one"
            ]
            [ Html.text "−" ]
        ]


{-| A row with the level's commands, if it offers any, a button each, and
who the sappers attack; under it a line saying what the commands do, or,
while aiming, where to click.
-}
viewCommands : Messages msg -> Context -> Html msg
viewCommands messages context =
    case Level.commands (Game.level context.game) of
        [] ->
            case viewSapperTarget messages context.game of
                [] ->
                    Html.text ""

                sapperTarget ->
                    Html.div [ Html.Attributes.class "row" ] sapperTarget

        offered ->
            let
                aim : Aim
                aim =
                    Aim.inForce context.game context.aim

                line : String
                line =
                    case aim of
                        Aiming command ->
                            case (Command.stats command).effect of
                                Command.Hasten _ ->
                                    "Click the board where your units should rally."

                        NotAiming ->
                            String.join " " (List.map (\command -> (Command.stats command).description) offered)
                                ++ (if not (Game.isInAssault context.game) then
                                        " Use it once the assault is under way."

                                    else if List.isEmpty (Game.units context.game) then
                                        " Use it once your units are on the field."

                                    else
                                        ""
                                   )
            in
            Html.div []
                [ Html.div [ Html.Attributes.class "row" ]
                    -- The commands last, next to the line that describes them.
                    (viewSapperTarget messages context.game
                        ++ [ Html.div [ Html.Attributes.class "group" ]
                                (Html.span [] [ Html.text "Command:" ] :: List.map (commandButton messages context.game aim) offered)
                           ]
                    )
                , Html.p [ Html.Attributes.class "command-description" ] [ Html.text line ]
                ]


commandButton : Messages msg -> Game -> Aim -> Command -> Html msg
commandButton messages game aim command =
    let
        stats : Command.Stats
        stats =
            Command.stats command

        label : String
        label =
            if aim == Aiming command then
                "Cancel " ++ String.toLower stats.name

            else
                let
                    cooldownSeconds : Int
                    cooldownSeconds =
                        Clock.toSeconds (Game.commandCooldown command game)
                in
                if cooldownSeconds > 0 then
                    stats.name ++ " (ready in " ++ String.fromInt cooldownSeconds ++ " s)"

                else
                    stats.name ++ " (cost " ++ String.fromInt stats.cost ++ ")"
    in
    Html.button
        [ Html.Events.onClick (messages.aimCommand command)
        , Html.Attributes.disabled (not (Game.canCommand command game))
        , Html.Attributes.attribute "aria-pressed"
            (if aim == Aiming command then
                "true"

             else
                "false"
            )
        ]
        [ Html.text label ]


statusText : Context -> String
statusText ({ clock } as context) =
    case Clock.pausedBecause clock of
        Just Clock.TabHidden ->
            "Paused (the tab was hidden)."

        Just Clock.PlayerPaused ->
            "Paused."

        Nothing ->
            runningStatusText context


runningStatusText : Context -> String
runningStatusText { clock, game, campaign } =
    case Game.status game of
        Planning ->
            "Planning: send units to a lane, then start the assault. You can keep sending units once it's under way."

        BetweenWaves ->
            let
                next : Int
                next =
                    Game.wave game

                -- Whether the coming wave brings towers (a level may add
                -- only budget).
                newTowers : Bool
                newTowers =
                    Game.comingWave game
                        |> Maybe.map (\coming -> not (List.isEmpty coming.towers))
                        |> Maybe.withDefault False
            in
            "Wave "
                ++ String.fromInt (next - 1)
                ++ " is over"
                ++ (if newTowers then
                        " and new towers stand"

                    else
                        ""
                   )
                ++ (case Game.reserveAnswered game of
                        Just target ->
                            ". The reserve went up beside " ++ targetName target

                        Nothing ->
                            ""
                   )
                ++ ". Send units for wave "
                ++ String.fromInt next
                ++ ", then start it."

        Assault Stalled ->
            "Your units are spent and the keep still stands. Send more, or restart."

        Assault Running ->
            let
                fieldIsEmpty : Bool
                fieldIsEmpty =
                    List.isEmpty (Game.units game) && List.isEmpty (Game.marching game)
            in
            if fieldIsEmpty && not (List.isEmpty (Game.brokenGates game)) then
                -- Only the rebuilding goes on: say what waiting costs.
                if List.isEmpty (Game.waiting game) then
                    "Your units are spent and the defenders are rebuilding. Send more before the gate closes, or restart."

                else
                    "Your units are holding and the defenders are rebuilding. Charge before the gate closes."

            else if fieldIsEmpty && not (List.isEmpty (Game.waiting game)) then
                "Your units are holding. Charge when you are ready, before their time is up."

            else
                case Clock.speed clock of
                    Clock.Normal ->
                        "Assault in progress." ++ waveRule game

                    Clock.Double ->
                        "Assault in progress (2× speed)." ++ waveRule game

        Over Victory ->
            "Victory! The keep has fallen. "
                ++ String.fromInt (Game.savings game)
                ++ " budget left, "
                ++ countOf (Game.survivors game) "unit" "units"
                ++ " survived. This level has paid "
                ++ String.fromInt (Campaign.paid (Game.level game) campaign)
                ++ " of its 3 renown. You have "
                ++ String.fromInt (Campaign.renown campaign).left
                ++ " to spend in the armory."

        Over Defeat ->
            "Defeat: the assault is spent and the keep still stands."


{-| While a wave with another after it runs: what ends it. In the last wave
an empty field waits for more units instead, so there is nothing to say.
-}
waveRule : Game -> String
waveRule game =
    if Game.wave game < Game.waveCount game then
        " This wave ends when none of your units are left; unspent budget carries over."

    else
        ""


{-| Where the reserve goes, in words: a road's name, or "every road".
-}
targetName : Game.ReserveTarget -> String
targetName target =
    case target of
        Game.EveryLane ->
            "every road"

        Game.Beside lane ->
            Lane.name lane


{-| What stands on the level: a line for each kind of tower, then ranks above
the first, a reserve, gates and tar if it has any, saying what each does. Where
that is more than `mostDefenderLines`, the towers are only named, on a line for
each wave: by then the player has met them all, and pointing at one describes
it.
-}
viewDefenders : Level -> Html msg
viewDefenders level =
    let
        kinds : List ( Int, Tower.TowerKind )
        kinds =
            List.filterMap (\kind -> Level.firstWaveOf kind level |> Maybe.map (\wave -> ( wave, kind ))) Tower.all

        others : List (Html msg)
        others =
            List.concat
                [ case List.filter ((/=) Tower.RankOne) (Level.ranks level) of
                    [] ->
                        []

                    built ->
                        [ line "Gold studs" (String.join ". " (List.map rankText built) ++ ".") ]
                , if List.all (.reserve >> List.isEmpty) (Level.waves level) then
                    []

                  else
                    [ line "Reserve" Level.reserveDescription ]
                , if List.isEmpty (Level.gates level) then
                    []

                  else
                    [ line "Gate" (Level.gateDescription level) ]
                , if List.isEmpty (Level.tarPits level) then
                    []

                  else
                    [ line "Tar" Level.tarPitDescription ]
                ]

        line : String -> String -> Html msg
        line name description =
            Html.li [] [ Html.text (name ++ ": " ++ description) ]
    in
    Html.div [ Html.Attributes.class "defenders" ]
        [ Html.span [] [ Html.text "Defenders:" ]
        , Html.ul []
            ((if List.length kinds + List.length others > mostDefenderLines then
                viewKindsNamed kinds

              else
                List.map
                    (\( wave, kind ) ->
                        line
                            ((Tower.stats kind).name
                                ++ (if wave > 1 then
                                        " (from wave " ++ String.fromInt wave ++ ")"

                                    else
                                        ""
                                   )
                            )
                            (Tower.stats kind).description
                    )
                    kinds
             )
                ++ others
            )
        ]


{-| What a rank adds to a tower: "rank II, 40% more HP, 20% faster fire". Every
kind has the same HP at rank I, so any will do to compare.
-}
rankText : Tower.Rank -> String
rankText rank =
    let
        plain : Int
        plain =
            Tower.maxHp Tower.RankOne Tower.Archer
    in
    "rank "
        ++ Tower.rankName rank
        ++ ", "
        ++ String.fromInt ((Tower.maxHp rank Tower.Archer - plain) * 100 // plain)
        ++ "% more HP, "
        ++ String.fromInt (Tower.fasterPercent rank)
        ++ "% faster fire"


{-| The most lines of the defenders list that fit beside a full set of units
in the smallest desktop window, 1280 x 720.
-}
mostDefenderLines : Int
mostDefenderLines =
    7


{-| These kinds of tower by name, those there from the start first, then a
line for each later wave that brings new ones.
-}
viewKindsNamed : List ( Int, Tower.TowerKind ) -> List (Html msg)
viewKindsNamed kinds =
    let
        ( first, later ) =
            List.partition (\( wave, _ ) -> wave == 1) kinds

        names : List ( Int, Tower.TowerKind ) -> String
        names some =
            String.join ", " (List.map (\( _, kind ) -> (Tower.stats kind).name) some)
    in
    Html.li [] [ Html.text (names first ++ ". Point at (or tap) a tower to see what it does.") ]
        :: (List.map Tuple.first later
                |> List.maximum
                |> Maybe.map (List.range 2)
                |> Maybe.withDefault []
                |> List.map (\number -> ( number, List.filter (\( wave, _ ) -> wave == number) later ))
                |> List.filter (\( _, brought ) -> not (List.isEmpty brought))
                |> List.map (\( number, brought ) -> Html.li [] [ Html.text ("From wave " ++ String.fromInt number ++ ": " ++ names brought ++ ".") ])
           )


{-| What the hovered tile holds, if anything worth describing: a tower (its
HP and what it does, or how many towers a lookout is speeding up), a gate,
or tar.
-}
hoverText : Game -> Tile -> Maybe String
hoverText game tile =
    case List.filter (\tower -> tower.tile == tile) (Game.towers game) of
        tower :: _ ->
            let
                stats : Tower.Stats
                stats =
                    Tower.stats tower.kind

                called : String
                called =
                    if tower.rank == Tower.RankOne then
                        stats.name

                    else
                        stats.name ++ " " ++ Tower.rankName tower.rank
            in
            Just
                (case tower.condition of
                    Battle.Standing standing ->
                        called
                            ++ " ("
                            ++ String.fromInt (Hp.left standing.hp)
                            ++ "/"
                            ++ String.fromInt (Tower.maxHp tower.rank tower.kind)
                            ++ " HP): "
                            ++ (case stats.role of
                                    Tower.Shoots shooter ->
                                        stats.description ++ damageText shooter.damage

                                    Tower.Spots _ ->
                                        "speeding up " ++ countOf (List.length (Game.spedUpBy tile game)) "tower" "towers" ++ ", outlined in white."
                               )
                            ++ sapperText game tile

                    Battle.Destroyed ->
                        called ++ ": destroyed."
                )

        [] ->
            let
                level : Level
                level =
                    Game.level game
            in
            if List.any (\site -> site.tile == tile) (Level.gates level) then
                case List.filter (\gate -> gate.tile == tile) (Game.gates game) of
                    gate :: _ ->
                        Just ("Gate (" ++ String.fromInt (Hp.left gate.hp) ++ "/" ++ String.fromInt (Hp.most gate.hp) ++ " HP): " ++ Level.gateDescription level)

                    [] ->
                        Just
                            (case List.filter (\broken -> broken.gate.tile == tile) (Game.brokenGates game) of
                                rebuilding :: _ ->
                                    "Gate: broken; " ++ rebuiltText rebuilding ++ "."

                                [] ->
                                    "Gate: broken."
                            )

            else if List.member tile (Level.tarPits level) then
                Just ("Tar: " ++ Level.tarPitDescription)

            else
                Nothing


{-| What sappers can do about the standing tower on this tile, on a level
that has them, while the game goes on.
-}
sapperText : Game -> Tile -> String
sapperText game tile =
    if Game.canMark tile game then
        if Maybe.map .tile (Game.markedTower game) == Just tile then
            " Your sappers go for it. The Sappers button chooses another."

        else
            " The Sappers button (or a mouse click here) sends your sappers for it."

    else if List.member Unit.Sapper (Level.units (Game.level game)) && List.all (\lane -> Lane.sapStop lane tile == Nothing) (Level.lanes (Game.level game)) then
        " Too far from the road for sappers."

    else
        ""


{-| What a tower's hit takes, unless its description already says (the
ballista's half).
-}
damageText : Tower.Damage -> String
damageText damage =
    case damage of
        Tower.Roll { min, max } ->
            " " ++ String.fromInt min ++ " to " ++ String.fromInt max ++ " damage a hit."

        Tower.Fixed amount ->
            " " ++ String.fromInt amount ++ " damage a hit."

        Tower.ShareOfMaxHp _ ->
            ""


{-| When a broken gate stands again, or what holds it open.
-}
rebuiltText : Battle.BrokenGate -> String
rebuiltText { left } =
    if Ticks.isZero left then
        "your units hold it open"

    else
        "rebuilt in " ++ String.fromInt (Clock.toSeconds left) ++ " s"


countOf : Int -> String -> String -> String
countOf n one many =
    if n == 1 then
        "1 " ++ one

    else
        String.fromInt n ++ " " ++ many


{-| Each standing gate's HP, if the level has gates at all.
-}
viewGates : Game -> Html msg
viewGates game =
    if List.isEmpty (Level.gates (Game.level game)) then
        Html.text ""

    else
        Html.p [ Html.Attributes.class "stat" ]
            [ Html.text
                (case List.map (\gate -> String.fromInt (Hp.left gate.hp) ++ " / " ++ String.fromInt (Hp.most gate.hp) ++ " HP") (Game.gates game) ++ List.map rebuiltText (Game.brokenGates game) of
                    [] ->
                        "Gates: all broken"

                    states ->
                        "Gates: " ++ String.join ", " states
                )
            ]


viewBattleCounts : Game -> Html msg
viewBattleCounts game =
    let
        held : Int
        held =
            Game.queue game |> List.filter .held |> List.length
    in
    Html.p []
        [ Html.text
            (String.fromInt (List.length (Game.units game))
                ++ " on the field, "
                ++ String.fromInt (List.length (Game.marching game))
                ++ " waiting to enter"
                ++ (if held > 0 then
                        ", " ++ String.fromInt held ++ " held"

                    else
                        ""
                   )
            )
        ]


{-| A unit's button: its name and cost, and, if the level limits it, how
many more may be used this game.

The recording knows a button by its text, and this one's changes from level
to level and order to order. Its `data-telemetry-id` keeps it one button.

-}
unitButton : Messages msg -> Game -> UnitKind -> UnitKind -> Html msg
unitButton messages game selected kind =
    let
        stats : Unit.Stats
        stats =
            Unit.stats kind

        left : String
        left =
            case Game.remaining kind game of
                Just count ->
                    ", " ++ String.fromInt count ++ " left"

                Nothing ->
                    ""
    in
    Html.button
        [ Html.Events.onClick (messages.selectUnitType kind)
        , Html.Attributes.attribute "data-telemetry-id" ("unit." ++ String.toLower stats.name)
        , Html.Attributes.attribute "aria-pressed"
            (if kind == selected then
                "true"

             else
                "false"
            )
        ]
        [ Html.text (stats.name ++ " (cost " ++ String.fromInt stats.cost ++ left ++ ")") ]


deployButton : Messages msg -> UnitKind -> Game -> Lane -> Html msg
deployButton messages selected game lane =
    Html.button
        [ Html.Events.onClick (messages.deployToLane lane)
        , Html.Attributes.disabled (not (Game.canDeploy selected game))
        ]
        [ Html.text ("Deploy to " ++ Lane.name lane ++ " lane") ]


{-| A road's way in: send the selected unit there, hold the units sent there
at its entry, and, while it holds, charge with those gathered.
-}
viewEntry : Messages msg -> UnitKind -> Game -> Lane -> Html msg
viewEntry messages selected game lane =
    let
        holding : Bool
        holding =
            Game.isHolding lane game

        seconds : String
        seconds =
            String.fromInt (Clock.toSeconds (Game.holdLeft game)) ++ " s"
    in
    Html.span [ Html.Attributes.class "entry" ]
        [ deployButton messages selected game lane
        , Html.button
            [ Html.Events.onClick
                (if holding then
                    messages.openEntry lane

                 else
                    messages.holdEntry lane
                )
            , Html.Attributes.attribute "aria-label" ("Hold units at " ++ Lane.name lane)
            , Html.Attributes.attribute "aria-pressed"
                (if holding then
                    "true"

                 else
                    "false"
                )
            , Html.Attributes.disabled (not (Game.canHold game))
            , Html.Attributes.title
                (if holding then
                    "Units sent here wait outside until you press Charge, for " ++ seconds ++ " of the assault at most; then every road opens. Press to stop holding: everyone here walks in, and so do those you send next."

                 else if Game.canHold game then
                    "Units sent here, and those still outside, will wait until you press Charge, for " ++ seconds ++ " of the assault at most."

                 else
                    "There is no time left for holding in this assault."
                )
            ]
            [ Html.text
                (if holding then
                    "Holding (" ++ seconds ++ ")"

                 else
                    "Hold"
                )
            ]
        , if holding then
            Html.button
                [ Html.Events.onClick (messages.chargeEntry lane)
                , Html.Attributes.disabled (not (Game.canCharge lane game))
                , Html.Attributes.attribute "aria-label" ("Charge from " ++ Lane.name lane ++ ", " ++ countOf (List.length (Game.mustered lane game)) "unit" "units" ++ " held")
                , Html.Attributes.title "Send in the units held here, in the order you sent them. The road goes on holding the next ones."
                ]
                [ Html.text ("Charge (" ++ String.fromInt (List.length (Game.mustered lane game)) ++ ")") ]

          else
            Html.text ""
        ]


{-| Which tower the sappers go for, and a button that marks the next one, as
clicking it on the board does. The button's own text is the tower's name.
Nothing where no sapper could attack one.
-}
viewSapperTarget : Messages msg -> Game -> List (Html msg)
viewSapperTarget messages game =
    let
        choices : List { tile : Tile, name : String }
        choices =
            Game.markable game
                |> List.map
                    (\{ tower, number } ->
                        { tile = tower.tile
                        , name =
                            (Tower.stats tower.kind).name
                                ++ (number |> Maybe.map (\n -> " " ++ String.fromInt n) |> Maybe.withDefault "")
                        }
                    )

        marked : List { tile : Tile, name : String }
        marked =
            case Game.markedTower game of
                Just tower ->
                    List.filter (\choice -> choice.tile == tower.tile) choices

                Nothing ->
                    []

        -- The choice after the marked one. After the last, the last again,
        -- which takes the mark off it.
        next : Maybe Tile
        next =
            case marked of
                current :: _ ->
                    List.map2 Tuple.pair choices (List.drop 1 choices)
                        |> List.filter (\( choice, _ ) -> choice == current)
                        |> List.head
                        |> Maybe.map (\( _, following ) -> following.tile)
                        |> Maybe.withDefault current.tile
                        |> Just

                [] ->
                    Maybe.map .tile (List.head choices)
    in
    case next of
        Just tile ->
            let
                ( short, long ) =
                    case marked of
                        current :: _ ->
                            ( current.name, current.name )

                        [] ->
                            ( "first tower", "the first tower beside the road" )
            in
            [ Html.div [ Html.Attributes.class "group sapper-target" ]
                [ Html.span [] [ Html.text "Sappers:" ]
                , Html.button
                    [ Html.Events.onClick (messages.markTower tile)
                    , Html.Attributes.attribute "aria-label" ("Sappers attack: " ++ long ++ ". Choose the next tower")
                    , Html.Attributes.title "The tower your sappers attack. Click for the next one along the road, or click a tower on the board."
                    ]
                    [ Html.text (short ++ " ▸") ]
                ]
            ]

        Nothing ->
            []
