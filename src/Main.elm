port module Main exposing (Effect(..), LevelList, Model, Msg(..), Ring, Screen(..), Session, aimRing, boardClick, init, keyDecoder, main, rangeRings, startCampaign, telemetry, update, updateWithEffect, view, wantsAnimationFrames)

import Angle
import Browser
import Browser.Events exposing (Visibility(..))
import Color
import Dict
import Direction3d
import FrameReadout exposing (FrameReadout)
import Game exposing (Game, Outcome(..), Progress(..), Status(..))
import Game.Battle as Battle
import Game.Board exposing (Tile)
import Game.Campaign as Campaign exposing (Campaign)
import Game.Clock as Clock exposing (Clock)
import Game.Command as Command exposing (Command)
import Game.Lane as Lane exposing (Lane)
import Game.Level as Level exposing (Level)
import Game.Tower as Tower
import Game.Unit as Unit exposing (UnitKind)
import Game.World exposing (WorldCoordinates)
import Html exposing (Html)
import Html.Attributes
import Html.Events
import Hud
import Illuminance
import Json.Decode as Decode exposing (Decoder)
import Json.Encode as Encode
import Length
import LevelInPlay exposing (LevelInPlay)
import LevelSelect
import Point2d
import Random
import Render.Bars
import Render.Board
import Render.Camera
import Render.Layout as Layout exposing (Window)
import Render.Picking as Picking
import Render.Rings
import Render.Shots
import Render.Structures
import Render.Units
import SavedProgress
import Scene3d
import Scene3d.Light as Light
import Telemetry exposing (Prop(..))
import UnitChoice exposing (UnitChoice)



-- MODEL


{-| `window` is the browser window's inner size in CSS pixels, kept up to
date as it is resized; the board takes what the side panel leaves.
`pixelRatio` is the screen's `devicePixelRatio` when the page loaded.
`devControls` shows the frame-time button: on for the dev server, off in
the hosted game (the owner's choice, Phase 9; the F key works in both).
-}
type alias Model =
    { campaign : Campaign
    , screen : Screen
    , frameReadout : FrameReadout
    , window : Window
    , pixelRatio : Float
    , devControls : Bool
    }


{-| What the player is looking at.

  - `ChoosingLevel list`: the list of levels (`LevelList`).
  - `Playing session`: a level being played. Everything that only makes
    sense while playing lives in the session, so entering or leaving a
    level builds a fresh one and nothing stale can carry over.

-}
type Screen
    = ChoosingLevel LevelList
    | Playing Session


{-| The list of levels: `seed` is the random state the next level chosen
starts from; `confirmingReset` is whether it is asking "forget your
progress?" after "Reset progress" was clicked. Leaving the list forgets
the question.
-}
type alias LevelList =
    { seed : Random.Seed
    , confirmingReset : Bool
    }


{-| What the page is asked to do outside the app after a message. Saved
progress is the only one: whenever it changes (a first win, a better
result, or a reset), it goes to `main.js` through the `saveProgress` port to
be kept in `localStorage`. A value, not a `Cmd`, so tests can see it.
-}
type Effect
    = NoEffect
    | SaveProgress Campaign.Progress


{-| The page's first port (the owner approved it under hard rule 5, Phase 9):
`main.js` stores what it is given in `localStorage`.
-}
port saveProgress : Encode.Value -> Cmd msg


{-| A level being played: the game and its board, the clock that ticks it,
the unit the deploy buttons send, the tile under the mouse, and whether
the next board click aims a command.
-}
type alias Session =
    { play : LevelInPlay
    , clock : Clock
    , unitChoice : UnitChoice
    , hoveredTile : Maybe Tile
    , aim : Hud.Aim
    }


type Msg
    = ChooseLevel Level
    | ReturnToLevelSelect
    | SelectUnitType UnitKind
    | DeployToLane Lane
    | StartAssault
    | PauseGame
    | ResumeGame
    | ChangeSpeed Clock.Speed
    | RestartGame
    | ToggleFrameTimeReadout
    | PointAtTile (Maybe Tile)
    | AimCommand Command
    | UseCommandAt Command Tile
    | TakeBackOrder Int Battle.Order
    | FrameElapsed Float
    | TabVisibilityChanged Visibility
    | WindowResized Int Int
    | AskToResetProgress
    | ResetProgress
    | KeepProgress


{-| What `main.js` passes at the start: the window's inner size and the
screen's pixel ratio, the progress it read from `localStorage` (nothing
won if there was none or it can't be read), a random number to seed the
game with, and,
for test runs only, the page's `?level=` name (`null`, so `Nothing`, in a
production build).
-}
type alias Flags =
    { testLevel : Maybe String
    , window : Window
    , pixelRatio : Float
    , savedProgress : Campaign.Progress
    , seed : Int
    , devControls : Bool
    }


{-| The flags, each field decoded on its own: a missing or malformed field
falls back to its default (no test level, the smallest window the game
supports, a pixel ratio of 1) and leaves the others alone. So a wrong shape
from `main.js` starts the game anyway instead of throwing at start-up.
-}
flagsDecoder : Decoder Flags
flagsDecoder =
    Decode.map6 Flags
        (withDefault defaultFlags.testLevel (Decode.field "testLevel" (Decode.nullable Decode.string)))
        (withDefault defaultFlags.window
            (Decode.field "window"
                (Decode.map2 Window
                    (Decode.field "width" Decode.int)
                    (Decode.field "height" Decode.int)
                )
            )
        )
        (withDefault defaultFlags.pixelRatio (Decode.field "pixelRatio" Decode.float))
        (withDefault defaultFlags.savedProgress (Decode.field "savedProgress" SavedProgress.decoder))
        (withDefault defaultFlags.seed (Decode.field "seed" Decode.int))
        (withDefault defaultFlags.devControls (Decode.field "devControls" Decode.bool))


{-| What a flag is when `main.js` leaves it out or passes the wrong shape:
no test level, the smallest window the game supports, a pixel ratio of 1,
nothing won, a fixed seed (test runs leave it out, so they repeat), and no
developer controls (as in the hosted game).
-}
defaultFlags : Flags
defaultFlags =
    { testLevel = Nothing, window = Layout.smallestWindow, pixelRatio = 1, savedProgress = { won = [], bests = Dict.empty }, seed = 2026, devControls = False }


withDefault : a -> Decoder a -> Decoder a
withDefault fallback decoder =
    Decode.oneOf [ decoder, Decode.succeed fallback ]


{-| The built-in campaign, on the list of levels, in the window `main.js`
measured. On the dev server a built-in level named by `testLevel` starts
being played at once, locked or not. Any other name is ignored.
-}
init : Decode.Value -> ( Model, Cmd Msg )
init json =
    let
        flags : Flags
        flags =
            Decode.decodeValue flagsDecoder json
                |> Result.withDefault defaultFlags

        seed : Random.Seed
        seed =
            Random.initialSeed flags.seed

        campaignStart : Model
        campaignStart =
            startCampaign Level.all seed
                |> (\model ->
                        { model
                            | window = flags.window
                            , pixelRatio = flags.pixelRatio
                            , devControls = flags.devControls
                            , campaign = Campaign.restore flags.savedProgress model.campaign
                        }
                   )
    in
    case List.filter (\level -> Just (Level.name level) == flags.testLevel) Level.all of
        level :: _ ->
            ( { campaignStart | screen = Playing (startSession level seed) }, Cmd.none )

        [] ->
            ( campaignStart, Cmd.none )


{-| The app at the start of a campaign over these levels: on the list of
levels, nothing won, in the smallest window the game supports at 1x.
`seed` is the random state the first level chosen starts from.

@test-helper: tests start campaigns of their own levels; the game starts
the built-in one through `init`.

-}
startCampaign : List Level -> Random.Seed -> Model
startCampaign levels seed =
    { campaign = Campaign.start levels
    , screen = ChoosingLevel { seed = seed, confirmingReset = False }
    , frameReadout = FrameReadout.hidden
    , window = Layout.smallestWindow
    , pixelRatio = 1
    , devControls = False
    }


{-| A fresh session on a level: a new game from `seed`, a running clock,
nothing hovered, and the level's first unit selected.
-}
startSession : Level -> Random.Seed -> Session
startSession level seed =
    { play = LevelInPlay.start level seed
    , clock = Clock.start
    , unitChoice = UnitChoice.forLevel level
    , aim = Hud.NotAiming
    , hoveredTile = Nothing
    }



-- UPDATE


update : Msg -> Model -> ( Model, Cmd Msg )
update msg model =
    let
        ( updated, effect ) =
            updateWithEffect msg model
    in
    ( updated, Cmd.batch [ perform effect, Telemetry.send (telemetry msg model updated) ] )


{-| `update`, with what it asks of the page as a value tests can check.
Progress is saved whenever it changes, and only then.
-}
updateWithEffect : Msg -> Model -> ( Model, Effect )
updateWithEffect msg model =
    let
        updated : Model
        updated =
            recordVictory (updateModel msg model)

        progress : Campaign.Progress
        progress =
            Campaign.progress updated.campaign
    in
    if progress /= Campaign.progress model.campaign then
        ( updated, SaveProgress progress )

    else
        ( updated, NoEffect )


perform : Effect -> Cmd Msg
perform effect =
    case effect of
        NoEffect ->
            Cmd.none

        SaveProgress progress ->
            saveProgress (SavedProgress.encode progress)


{-| If the level being played has just been won, note it in the campaign,
and how well it went. Recording a victory twice changes nothing, so this can run after every message.
-}
recordVictory : Model -> Model
recordVictory model =
    case model.screen of
        Playing session ->
            case Game.status (gameOf session) of
                Over Victory ->
                    { model
                        | campaign =
                            model.campaign
                                |> Campaign.recordWin (Game.level (gameOf session))
                                |> Campaign.recordBest (Game.level (gameOf session))
                                    { budgetLeft = Game.budget (gameOf session), survivors = Game.survivors (gameOf session) }
                    }

                Over Defeat ->
                    model

                Planning ->
                    model

                BetweenWaves ->
                    model

                Assault _ ->
                    model

        ChoosingLevel _ ->
            model


updateModel : Msg -> Model -> Model
updateModel msg model =
    case model.screen of
        ChoosingLevel list ->
            updateLevelSelect msg list model

        Playing session ->
            updatePlaying msg session model |> dropLapsedAim


{-| An aim the game no longer allows (out of money, no units on the field,
the wave over) is put down for good, so it can't come back by itself when
the command is allowed again (a refund, the next wave).
-}
dropLapsedAim : Model -> Model
dropLapsedAim model =
    case model.screen of
        Playing session ->
            { model | screen = Playing { session | aim = Hud.aimed session.aim (gameOf session) } }

        ChoosingLevel _ ->
            model


{-| Messages on the list of levels. It has no game, board or readout, so
everything but choosing a level and resizing the window is ignored here.
Every message is listed, so a new one is a compile error until this screen
says what it does.
-}
updateLevelSelect : Msg -> LevelList -> Model -> Model
updateLevelSelect msg list model =
    case msg of
        ChooseLevel level ->
            chooseLevel level list.seed model

        AskToResetProgress ->
            -- Only once something is won (the button shows only then).
            if List.isEmpty (Campaign.wonNames model.campaign) then
                model

            else
                { model | screen = ChoosingLevel { list | confirmingReset = True } }

        ResetProgress ->
            -- Only as the answer to "forget your progress?".
            if list.confirmingReset then
                { model
                    | campaign = Campaign.reset model.campaign
                    , screen = ChoosingLevel { list | confirmingReset = False }
                }

            else
                model

        KeepProgress ->
            { model | screen = ChoosingLevel { list | confirmingReset = False } }

        WindowResized width height ->
            { model | window = { width = width, height = height } }

        ReturnToLevelSelect ->
            model

        SelectUnitType _ ->
            model

        DeployToLane _ ->
            model

        StartAssault ->
            model

        PauseGame ->
            model

        ResumeGame ->
            model

        ChangeSpeed _ ->
            model

        RestartGame ->
            model

        ToggleFrameTimeReadout ->
            model

        PointAtTile _ ->
            model

        AimCommand _ ->
            model

        UseCommandAt _ _ ->
            model

        TakeBackOrder _ _ ->
            model

        FrameElapsed _ ->
            model

        TabVisibilityChanged _ ->
            model


{-| Messages while a level is being played. Every message is listed, so a
new one is a compile error until this screen says what it does.
-}
updatePlaying : Msg -> Session -> Model -> Model
updatePlaying msg session model =
    let
        withSession : Session -> Model
        withSession changed =
            { model | screen = Playing changed }
    in
    case msg of
        ChooseLevel level ->
            -- "Next level" after a victory. The new game continues from the
            -- current game's random state, so replays roll differently.
            chooseLevel level (Game.seed (gameOf session)) model

        ReturnToLevelSelect ->
            { model | screen = ChoosingLevel { seed = Game.seed (gameOf session), confirmingReset = False } }

        WindowResized width height ->
            -- The board moved under the mouse, so the hovered tile is
            -- stale; the next mouse move picks again.
            { model
                | window = { width = width, height = height }
                , screen = Playing { session | hoveredTile = Nothing }
            }

        FrameElapsed deltaMs ->
            let
                ( ticks, clock ) =
                    Clock.advance deltaMs session.clock
            in
            { model
                | screen = Playing (changeGame (Game.steps ticks) { session | clock = clock })
                , frameReadout = FrameReadout.record deltaMs model.frameReadout
            }

        ToggleFrameTimeReadout ->
            { model | frameReadout = FrameReadout.toggle model.frameReadout }

        SelectUnitType kind ->
            withSession { session | unitChoice = UnitChoice.select kind session.unitChoice }

        DeployToLane lane ->
            withSession (changeGame (Game.deploy (UnitChoice.selected session.unitChoice) lane) session)

        AimCommand command ->
            -- The button toggles: picking the command being aimed puts it
            -- down. A command that can't be used now isn't picked up.
            if Hud.aimed session.aim (gameOf session) == Hud.Aiming command then
                withSession { session | aim = Hud.NotAiming }

            else if Game.canCommand command (gameOf session) then
                withSession { session | aim = Hud.Aiming command }

            else
                model

        UseCommandAt command tile ->
            withSession (changeGame (Game.command command tile) { session | aim = Hud.NotAiming })

        TakeBackOrder place order ->
            withSession (changeGame (Game.takeBack place order) session)

        StartAssault ->
            withSession (changeGame Game.startAssault session)

        PauseGame ->
            -- Only the assault has anything moving to pause.
            if Game.isInAssault (gameOf session) then
                withSession { session | clock = Clock.pause Clock.PlayerPaused session.clock }

            else
                model

        ResumeGame ->
            withSession { session | clock = Clock.resume session.clock }

        ChangeSpeed speed ->
            -- The speed control is shown only during the assault.
            if Game.isInAssault (gameOf session) then
                withSession { session | clock = Clock.setSpeed speed session.clock }

            else
                model

        RestartGame ->
            -- A pause belongs to the assault it interrupted, not to the new
            -- game; the chosen speed is the player's, so it stays. The
            -- selected unit goes back to the level's first, as on a fresh
            -- level (the owner's choice: a player once restarted and sent
            -- 15 scouts thinking footmen were selected).
            withSession
                (changeGame Game.restart
                    { session
                        | clock = Clock.restart session.clock
                        , unitChoice = UnitChoice.forLevel (Game.level (gameOf session))
                        , aim = Hud.NotAiming
                    }
                )

        PointAtTile tile ->
            withSession { session | hoveredTile = tile }

        TabVisibilityChanged Hidden ->
            case Game.status (gameOf session) of
                Assault _ ->
                    withSession { session | clock = Clock.pause Clock.TabHidden session.clock }

                -- Nothing is moving while planning, between waves or after
                -- the end, so there is nothing to protect by pausing.
                Planning ->
                    model

                BetweenWaves ->
                    model

                Over _ ->
                    model

        TabVisibilityChanged Visible ->
            model

        -- Progress is reset from the list of levels only.
        AskToResetProgress ->
            model

        ResetProgress ->
            model

        KeepProgress ->
            model


{-| Start playing a level from the list or from "Next level", if the
campaign has unlocked it, from the random state `seed`.
-}
chooseLevel : Level -> Random.Seed -> Model -> Model
chooseLevel level seed model =
    if Campaign.canPlay level model.campaign then
        { model | screen = Playing (startSession level seed) }

    else
        model


gameOf : Session -> Game
gameOf session =
    LevelInPlay.game session.play


changeGame : (Game -> Game) -> Session -> Session
changeGame change session =
    { session | play = LevelInPlay.mapGame change session.play }



-- TELEMETRY


{-| What the player just did, and how a level ended, as events for Rastro
(`Telemetry`), from the message and the model before and after it.

Player actions are sent when they did something: a locked level, or a
pause while planning, changes nothing and sends nothing. Orders, take-backs
and commands are sent either way, with `accepted` saying whether they were
paid for, because a refused order is the player trying something. A level
is won or lost by the frame that ends it, so the outcome is found by
comparing the game's status before and after, whatever the message.

Frames, pointing at tiles, resizing, the tab and the frame-time readout
send nothing: they are not decisions, and frames come sixty a second.

Every event on a level carries its name as `level`, so each can be read
on its own.

-}
telemetry : Msg -> Model -> Model -> List Telemetry.Event
telemetry msg before after =
    case ( before.screen, after.screen ) of
        ( ChoosingLevel list, _ ) ->
            onTheList msg list before after

        ( Playing session, Playing afterSession ) ->
            playerAction msg session afterSession ++ outcome session afterSession

        ( Playing session, ChoosingLevel _ ) ->
            playerAction msg session session


onTheList : Msg -> LevelList -> Model -> Model -> List Telemetry.Event
onTheList msg list before after =
    case ( msg, after.screen ) of
        ( ChooseLevel level, Playing _ ) ->
            [ event "level.started" [ ( "level", Text (Level.name level) ), ( "from", Text "list" ) ] ]

        ( AskToResetProgress, ChoosingLevel afterList ) ->
            if afterList.confirmingReset && not list.confirmingReset then
                [ event "progress.reset_asked" [] ]

            else
                []

        ( KeepProgress, _ ) ->
            if list.confirmingReset then
                [ event "progress.kept" [] ]

            else
                []

        ( ResetProgress, _ ) ->
            let
                forgotten : Int
                forgotten =
                    List.length (Campaign.wonNames before.campaign) - List.length (Campaign.wonNames after.campaign)
            in
            if forgotten > 0 then
                [ event "progress.reset" [ ( "levels_forgotten", Whole forgotten ) ] ]

            else
                []

        _ ->
            []


{-| A message while a level is played. `after` is the session after it,
or the same session when the message left the level.
-}
playerAction : Msg -> Session -> Session -> List Telemetry.Event
playerAction msg session after =
    let
        game : Game
        game =
            gameOf session

        afterGame : Game
        afterGame =
            gameOf after

        onLevel : String -> List ( String, Prop ) -> List Telemetry.Event
        onLevel name props =
            [ event name (( "level", Text (Level.name (Game.level game)) ) :: props) ]

        wave : ( String, Prop )
        wave =
            ( "wave", Whole (Game.wave game) )

        paidFor : ( String, Prop )
        paidFor =
            ( "accepted", Flag (Game.budget afterGame < Game.budget game) )

        playerPaused : Session -> Bool
        playerPaused s =
            Clock.pausedBecause s.clock == Just Clock.PlayerPaused
    in
    case msg of
        ChooseLevel level ->
            if Level.name (Game.level afterGame) == Level.name level && Level.name level /= Level.name (Game.level game) then
                [ event "level.started" [ ( "level", Text (Level.name level) ), ( "from", Text "next" ) ] ]

            else
                []

        ReturnToLevelSelect ->
            onLevel "level.left" [ ( "stage", Text (stageName game) ), wave ]

        RestartGame ->
            onLevel "level.restarted" [ ( "stage", Text (stageName game) ), wave ]

        SelectUnitType kind ->
            onLevel "unit.selected" [ ( "unit", Text (Unit.stats kind).name ) ]

        DeployToLane lane ->
            onLevel "unit.ordered" [ ( "unit", Text (Unit.stats (UnitChoice.selected session.unitChoice)).name ), ( "lane", Text (Lane.name lane) ), paidFor ]

        TakeBackOrder _ order ->
            if Game.budget afterGame > Game.budget game then
                onLevel "order.taken_back" [ ( "unit", Text (Unit.stats order.kind).name ), ( "lane", Text (Lane.name order.lane) ) ]

            else
                []

        StartAssault ->
            if Game.isInAssault afterGame && not (Game.isInAssault game) then
                onLevel "assault.started" [ wave ]

            else
                []

        PauseGame ->
            if playerPaused after && not (playerPaused session) then
                onLevel "game.paused" [ wave ]

            else
                []

        ResumeGame ->
            if playerPaused session && not (playerPaused after) then
                onLevel "game.resumed" [ wave ]

            else
                []

        ChangeSpeed speed ->
            if Clock.speed after.clock /= Clock.speed session.clock then
                onLevel "game.speed_changed" [ ( "speed", Text (speedName speed) ) ]

            else
                []

        AimCommand command ->
            if after.aim == Hud.Aiming command && session.aim /= Hud.Aiming command then
                onLevel "command.aimed" [ ( "command", Text (Command.stats command).name ) ]

            else
                []

        UseCommandAt command tile ->
            onLevel "command.used" [ ( "command", Text (Command.stats command).name ), ( "column", Whole tile.column ), ( "row", Whole tile.row ), paidFor ]

        ToggleFrameTimeReadout ->
            []

        PointAtTile _ ->
            []

        FrameElapsed _ ->
            []

        TabVisibilityChanged _ ->
            []

        WindowResized _ _ ->
            []

        AskToResetProgress ->
            []

        ResetProgress ->
            []

        KeepProgress ->
            []


{-| `level.won` or `level.lost` when this message ended the game being
played: it was not over before, and is after. A new game (a restart, or
the next level) is never an ending.
-}
outcome : Session -> Session -> List Telemetry.Event
outcome session after =
    let
        game : Game
        game =
            gameOf session

        afterGame : Game
        afterGame =
            gameOf after

        ended : String -> List Telemetry.Event
        ended name =
            [ event name [ ( "level", Text (Level.name (Game.level afterGame)) ), ( "wave", Whole (Game.wave afterGame) ) ] ]
    in
    case ( isOver game, Game.status afterGame ) of
        ( False, Over Victory ) ->
            ended "level.won"

        ( False, Over Defeat ) ->
            ended "level.lost"

        _ ->
            []


isOver : Game -> Bool
isOver game =
    case Game.status game of
        Over _ ->
            True

        Planning ->
            False

        BetweenWaves ->
            False

        Assault _ ->
            False


{-| How far the player had got, for leaving or restarting a level.
-}
stageName : Game -> String
stageName game =
    case Game.status game of
        Planning ->
            "planning"

        BetweenWaves ->
            "between_waves"

        Assault _ ->
            "assault"

        Over Victory ->
            "won"

        Over Defeat ->
            "lost"


speedName : Clock.Speed -> String
speedName speed =
    case speed of
        Clock.Normal ->
            "normal"

        Clock.Double ->
            "double"


event : String -> List ( String, Prop ) -> Telemetry.Event
event name props =
    { name = name, props = props }



-- SUBSCRIPTIONS


subscriptions : Model -> Sub Msg
subscriptions model =
    Sub.batch
        [ Browser.Events.onVisibilityChange TabVisibilityChanged
        , Browser.Events.onKeyDown keyDecoder
        , Browser.Events.onResize WindowResized
        , if wantsAnimationFrames model then
            Browser.Events.onAnimationFrameDelta FrameElapsed

          else
            Sub.none
        ]


{-| Animation frames drive the simulation and the frame-time readout. They are
only needed while a level is being played, and there only while the assault
has something moving (it isn't stalled) or the readout is shown, and never
while paused; otherwise the app doesn't redraw every frame. The list of
levels never needs them.
-}
wantsAnimationFrames : Model -> Bool
wantsAnimationFrames model =
    case model.screen of
        Playing session ->
            not (Clock.isPaused session.clock)
                && ((Game.status (gameOf session) == Assault Running)
                        || FrameReadout.isShown model.frameReadout
                   )

        ChoosingLevel _ ->
            False


{-| Keyboard shortcuts: F toggles the frame-time readout. Other keys, F with
Ctrl/Cmd/Alt (so the browser's Find still works), and auto-repeat from a held
key produce no message.
-}
keyDecoder : Decoder Msg
keyDecoder =
    Decode.map5
        (\key ctrl meta alt repeat ->
            String.toLower key == "f" && not (ctrl || meta || alt || repeat)
        )
        (Decode.field "key" Decode.string)
        (flag "ctrlKey")
        (flag "metaKey")
        (flag "altKey")
        (flag "repeat")
        |> Decode.andThen
            (\isShortcut ->
                if isShortcut then
                    Decode.succeed ToggleFrameTimeReadout

                else
                    Decode.fail "not a shortcut"
            )


{-| A boolean field of a keyboard event, treated as false when absent.
-}
flag : String -> Decoder Bool
flag name =
    Decode.oneOf [ Decode.field name Decode.bool, Decode.succeed False ]



-- VIEW


view : Model -> Html Msg
view model =
    case model.screen of
        ChoosingLevel list ->
            Html.main_ [ Html.Attributes.class "layout" ]
                [ Hud.title, LevelSelect.view levelSelectMessages { confirmingReset = list.confirmingReset } model.campaign ]

        Playing session ->
            -- The HUD in a side panel and the board filling the rest of
            -- the window, or, in a window taller than it is wide, the
            -- board across the top and the HUD below (Render.Layout).
            Html.main_
                [ Html.Attributes.class "playing"
                , Html.Attributes.classList
                    [ ( "board-above"
                      , case Layout.arrangement model.window of
                            Layout.BoardAbove _ ->
                                True

                            Layout.PanelBeside _ ->
                                False
                      )
                    ]
                ]
                (viewPlaying model session)


levelSelectMessages : LevelSelect.Messages Msg
levelSelectMessages =
    { chooseLevel = ChooseLevel
    , askToResetProgress = AskToResetProgress
    , resetProgress = ResetProgress
    , keepProgress = KeepProgress
    }


hudMessages : Hud.Messages Msg
hudMessages =
    { selectUnitType = SelectUnitType
    , deployToLane = DeployToLane
    , startAssault = StartAssault
    , pause = PauseGame
    , resume = ResumeGame
    , changeSpeed = ChangeSpeed
    , restart = RestartGame
    , returnToLevelSelect = ReturnToLevelSelect
    , chooseLevel = ChooseLevel
    , toggleFrameTimeReadout = ToggleFrameTimeReadout
    , aimCommand = AimCommand
    , takeBackOrder = TakeBackOrder
    }


viewPlaying : Model -> Session -> List (Html Msg)
viewPlaying model session =
    [ Hud.view hudMessages
        { game = gameOf session
        , clock = session.clock
        , unitChoice = session.unitChoice
        , hoveredTile = session.hoveredTile
        , campaign = model.campaign
        , devControls = model.devControls
        , frameReadout = model.frameReadout
        , aim = session.aim
        , arrangement = Layout.arrangement model.window
        }
    , Html.div
        [ Html.Attributes.class "board"
        , Html.Events.on "mousemove" (Decode.map PointAtTile (tileUnderMouse session model.window))
        , Html.Events.on "mouseleave" (Decode.succeed (PointAtTile Nothing))
        , Html.Events.on "click" (clickDecoder session model.window)
        ]
        [ scene model session ]
    ]


{-| Mouse position relative to the canvas, in CSS pixels, turned into a tile.
`offsetX`/`offsetY` are relative to the event's target element, which is the
canvas (it fills this wrapper exactly). The camera is the one `scene` draws
with in a window of this size.

Pointing at a tower or gate, base or top, points at its tile, as the eye
expects. While a command is aimed it is the ground that counts, so a tower
standing in front of the road can't take the aim.

-}
tileUnderMouse : Session -> Window -> Decoder (Maybe Tile)
tileUnderMouse session window =
    let
        game : Game
        game =
            gameOf session

        level : Level
        level =
            Game.level game

        solids : List Picking.Solid
        solids =
            case Hud.aimed session.aim game of
                Hud.Aiming _ ->
                    []

                Hud.NotAiming ->
                    Render.Structures.solids game

        viewport : Picking.Viewport
        viewport =
            Layout.boardViewport window
    in
    Decode.map2
        (\x y -> Picking.pointedAt solids (Level.size level) (Render.Camera.forLevel level viewport) viewport (Point2d.pixels x y))
        (Decode.field "offsetX" Decode.float)
        (Decode.field "offsetY" Decode.float)


{-| A click on the board, as `boardClick` decides. A click with nothing
to do points at the tile clicked (or at nothing, off the board), as the
mouse does when it moves: a touch screen has no hover, so tapping a tower
is how its description and range ring are shown.
-}
clickDecoder : Session -> Window -> Decoder Msg
clickDecoder session window =
    tileUnderMouse session window
        |> Decode.map
            (\tile ->
                Maybe.andThen (boardClick session) tile
                    |> Maybe.withDefault (PointAtTile tile)
            )


{-| What a click on a tile does: while a command is aimed (and usable),
use it there, on any tile; otherwise, on a lane tile, send the selected
unit to that lane; elsewhere, nothing.
-}
boardClick : Session -> Tile -> Maybe Msg
boardClick session tile =
    case Hud.aimed session.aim (gameOf session) of
        Hud.Aiming command ->
            Just (UseCommandAt command tile)

        Hud.NotAiming ->
            Level.laneAt (Game.level (gameOf session)) tile
                |> Maybe.map DeployToLane


{-| The board, drawn with the lights `Scene3d.sunny` uses. It is built
with `Scene3d.custom` only to choose the antialiasing: on a high-DPI
screen the canvas draws at the screen's resolution (supersampling by the
pixel ratio, which also smooths edges) while keeping its size in CSS
pixels, so the mouse still works in CSS pixels; at 1x it multisamples,
as `sunny` does.
-}
scene : Model -> Session -> Html Msg
scene model session =
    let
        game : Game
        game =
            gameOf session

        upDirection : Direction3d.Direction3d WorldCoordinates
        upDirection =
            Direction3d.positiveZ

        scale : Float
        scale =
            Layout.drawingScale model.pixelRatio
    in
    Scene3d.custom
        { lights =
            Scene3d.threeLights
                (Light.directional (Light.castsShadows False)
                    { direction = Direction3d.xyZ (Angle.degrees 60) (Angle.degrees -50)
                    , intensity = Illuminance.lux 80000
                    , chromaticity = Light.sunlight
                    }
                )
                (Light.overhead { upDirection = upDirection, chromaticity = Light.skylight, intensity = Illuminance.lux 20000 })
                (Light.overhead { upDirection = Direction3d.reverse upDirection, chromaticity = Light.daylight, intensity = Illuminance.lux 15000 })
        , exposure = Scene3d.exposureValue 15
        , toneMapping = Scene3d.noToneMapping
        , whiteBalance = Light.daylight
        , antialiasing =
            if scale > 1 then
                Scene3d.supersampling scale

            else
                Scene3d.multisampling
        , dimensions = Layout.boardDimensions model.window
        , camera = Render.Camera.forLevel (Game.level game) (Layout.boardViewport model.window)
        , clipDepth = Length.meters 0.1
        , background = Scene3d.backgroundColor (Color.rgb255 29 31 36)
        , entities =
            Render.Board.entity (LevelInPlay.board session.play)
                :: Render.Structures.entity (Game.level game) (Game.towers game) (Game.gates game)
                :: Render.Board.hoverHighlight session.hoveredTile
                :: Scene3d.group (Render.Rings.entities (rangeRings game session.hoveredTile))
                :: (case aimRing session of
                        Just ring ->
                            Render.Rings.reach ring

                        Nothing ->
                            Scene3d.nothing
                   )
                :: Render.Board.outlines
                    (case session.hoveredTile of
                        Just tile ->
                            Game.spedUpBy tile game |> List.map .tile

                        Nothing ->
                            []
                    )
                :: battleEntities game
        }


{-| While the player aims a command, its reach around the hovered tile:
where it would land if clicked. Nothing when not aiming (or the aim has
lapsed) or when the mouse is off the board.
-}
aimRing : Session -> Maybe { tile : Tile, radius : Length.Length }
aimRing session =
    case ( Hud.aimed session.aim (gameOf session), session.hoveredTile ) of
        ( Hud.Aiming command, Just tile ) ->
            case (Command.stats command).effect of
                Command.Hasten hasten ->
                    Just { tile = tile, radius = hasten.radius }

        ( Hud.Aiming _, Nothing ) ->
            Nothing

        ( Hud.NotAiming, _ ) ->
            Nothing


{-| A tower's range ring: centred on its tile, as wide as its kind's
range (how far it shoots, or for a lookout how far its speed-up reaches).
-}
type alias Ring =
    { tile : Tile
    , kind : Tower.TowerKind
    , radius : Length.Length
    }


{-| Which towers' range rings to draw (the owner's choice in Phase 8):
every standing tower's while the player plans, before the assault and
between waves; during the battle and after the end, only the hovered
tower's. Rubble has none.
-}
rangeRings : Game -> Maybe Tile -> List Ring
rangeRings game hovered =
    let
        planning : Bool
        planning =
            case Game.status game of
                Planning ->
                    True

                BetweenWaves ->
                    True

                Assault _ ->
                    False

                Over _ ->
                    False
    in
    Game.towers game
        |> List.filter (\tower -> tower.condition /= Battle.Destroyed && (planning || Just tower.tile == hovered))
        |> List.map (\tower -> { tile = tower.tile, kind = tower.kind, radius = (Tower.stats tower.kind).range })


{-| Units are drawn during the assault and frozen after the end; bolts only
while the assault runs. Nothing is on the field while planning. Health
bars (`Render.Bars`) go over whatever is hurt, units, towers and gates,
from the assault on; while planning nothing is hurt.
-}
battleEntities : Game -> List (Scene3d.Entity WorldCoordinates)
battleEntities game =
    case Game.status game of
        Assault _ ->
            Render.Units.entities (Game.units game) ++ Render.Shots.entities (Game.shots game) ++ Render.Bars.entities (Render.Bars.bars game)

        Planning ->
            stillEntities game

        BetweenWaves ->
            stillEntities game

        Over _ ->
            stillEntities game


stillEntities : Game -> List (Scene3d.Entity WorldCoordinates)
stillEntities game =
    Render.Units.entities (Game.units game) ++ Render.Bars.entities (Render.Bars.bars game)


main : Program Decode.Value Model Msg
main =
    Browser.element
        { init = init
        , update = update
        , view = view
        , subscriptions = subscriptions
        }
