import 'package:flutter/widgets.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

/// The single icon set of the app (Phosphor, MIT). Screens use these names and
/// never the package or `Icons` directly.
abstract final class WaveIcons {
  static const IconData home = PhosphorIconsRegular.house;
  static const IconData feed = PhosphorIconsRegular.textAlignLeft;
  static const IconData wave = PhosphorIconsRegular.waveform;
  static const IconData stats = PhosphorIconsRegular.chartBar;
  static const IconData heart = PhosphorIconsRegular.heart;
  static const IconData heartFill = PhosphorIconsFill.heart;
  static const IconData playlist = PhosphorIconsRegular.queue;
  static const IconData album = PhosphorIconsRegular.disc;
  static const IconData user = PhosphorIconsRegular.user;
  static const IconData users = PhosphorIconsRegular.users;
  static const IconData history = PhosphorIconsRegular.clockCounterClockwise;
  static const IconData plus = PhosphorIconsRegular.plus;
  static const IconData back = PhosphorIconsRegular.caretLeft;
  static const IconData forward = PhosphorIconsRegular.caretRight;
  static const IconData search = PhosphorIconsRegular.magnifyingGlass;
  static const IconData volume = PhosphorIconsRegular.speakerHigh;
  static const IconData volumeMute = PhosphorIconsRegular.speakerSlash;
  static const IconData settings = PhosphorIconsRegular.slidersHorizontal;
  static const IconData play = PhosphorIconsFill.play;
  static const IconData pause = PhosphorIconsFill.pause;
  static const IconData next = PhosphorIconsFill.skipForward;
  static const IconData previous = PhosphorIconsFill.skipBack;
  static const IconData shuffle = PhosphorIconsRegular.shuffle;
  static const IconData repeat = PhosphorIconsRegular.repeat;
  static const IconData queue = PhosphorIconsRegular.queue;
  static const IconData lyrics = PhosphorIconsRegular.microphoneStage;
  static const IconData notForMe = PhosphorIconsRegular.prohibit;
  static const IconData share = PhosphorIconsRegular.export;
  static const IconData more = PhosphorIconsRegular.dotsThree;
  static const IconData download = PhosphorIconsRegular.downloadSimple;
  static const IconData comment = PhosphorIconsRegular.chatCircle;
  static const IconData repost = PhosphorIconsRegular.repeat;
  static const IconData station = PhosphorIconsRegular.broadcast;
  static const IconData link = PhosphorIconsRegular.link;
  static const IconData check = PhosphorIconsRegular.check;
  static const IconData close = PhosphorIconsRegular.x;
  static const IconData chevronDown = PhosphorIconsRegular.caretDown;
  static const IconData grid = PhosphorIconsRegular.squaresFour;
  static const IconData list = PhosphorIconsRegular.listBullets;
  static const IconData drag = PhosphorIconsRegular.dotsSixVertical;
  static const IconData external = PhosphorIconsRegular.arrowSquareOut;
  static const IconData clock = PhosphorIconsRegular.clock;
  static const IconData warning = PhosphorIconsRegular.warning;

  // Controls the app already has that the redesign plan did not list.
  static const IconData chevronUp = PhosphorIconsRegular.caretUp;
  static const IconData refresh = PhosphorIconsRegular.arrowClockwise;
  static const IconData verified = PhosphorIconsRegular.sealCheck;
  static const IconData airplay = PhosphorIconsRegular.airplay;
  static const IconData speaker = PhosphorIconsRegular.speakerHifi;
  static const IconData bluetooth = PhosphorIconsRegular.bluetooth;
  static const IconData usb = PhosphorIconsRegular.usb;
  static const IconData logs = PhosphorIconsRegular.terminalWindow;
  static const IconData logout = PhosphorIconsRegular.signOut;
  static const IconData lock = PhosphorIconsRegular.lockSimple;
  static const IconData music = PhosphorIconsRegular.musicNote;
  static const IconData offline = PhosphorIconsRegular.cloudSlash;
}
