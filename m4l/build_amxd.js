#!/usr/bin/env node
/**
 * Generates both `Spaceprint Receiver.maxpat` (readable JSON) and
 * `Spaceprint Receiver.amxd` (ready-to-drop Ableton Live 12 Max for Live Audio Effect)
 * styled in Spaceprint's matte warm-gray / safety-orange / teal tactile hardware palette.
 *
 * Audio path:
 *   plugin~ (L/R)
 *     -> Dry branch + Wet branch:
 *        Wet: Pre-Delay (tapin~ / tapout~ 0–150ms)
 *          -> multiconvolve~ 2 2 zero (loaded from buffer~ #0_sp_ir)
 *          -> Hi Damp (onepole~ lowpass on wet signal)
 *          -> M/S Stereo Width + Mono Check (for checking binaural R-05 IRs on monitors!)
 *     -> Equal-power Dry/Wet mix -> Output Gain -> plugout~ (L/R)
 *
 * Control path:
 *   node.script server.js (@autostart 1)
 *     -> route status load_ir library_count
 *        - load_ir <path> <channels> <name> <rt60>:
 *            1. Loads WAV into `buffer~ #0_sp_ir` via `replace <path>`
 *            2. Routes `multiconvolve~` matrix (`set 1 1 #0_sp_ir 1`, `set 2 2 #0_sp_ir 2` for stereo
 *               or channel 1 for both when mono)
 *            3. Updates the Spaceprint device UI (space name, RT60 readout, orange waveform~ display)
 */

'use strict';

const fs = require('fs');
const path = require('path');

// Spaceprint Light Tactile Hardware Palette (normalized RGBA for Max)
const COLORS = {
  chassis: [0.937, 0.937, 0.914, 1.0],       // #EFEFE9 warm matte aluminum
  panel: [0.969, 0.969, 0.953, 1.0],         // #F7F7F3 recessed light surface
  border: [0.808, 0.804, 0.769, 1.0],        // #CECDC4 hairline border
  ink: [0.145, 0.149, 0.157, 1.0],           // #252628 crisp charcoal text
  mutedInk: [0.443, 0.447, 0.431, 1.0],      // #71726E telemetry secondary
  orange: [0.949, 0.329, 0.106, 1.0],        // #F2541B safety orange waveform & active dial
  teal: [0.122, 0.616, 0.545, 1.0],          // #1F9D8B online pill & decay accent
  tealBg: [0.855, 0.949, 0.925, 1.0],        // #DAF2EC soft online badge fill
  darkBtn: [0.165, 0.169, 0.176, 1.0],       // #2A2B2D tactile dark button
  white: [1.0, 1.0, 1.0, 1.0],
};

function box(id, maxclass, extra = {}) {
  return { box: { id, maxclass, ...extra } };
}

function patchline(srcId, srcOut, dstId, dstIn) {
  return {
    patchline: {
      source: [srcId, srcOut],
      destination: [dstId, dstIn],
    },
  };
}

function buildPatcher() {
  const boxes = [
    // =========================================================================
    // PRESENTATION BACKGROUND PANELS (Spaceprint Light Tactile Chassis)
    // =========================================================================
    box('bg_chassis', 'panel', {
      background: 1,
      bgcolor: COLORS.chassis,
      border: 1,
      bordercolor: COLORS.border,
      mode: 0,
      numinlets: 1,
      numoutlets: 0,
      patching_rect: [20, 20, 120, 40],
      presentation: 1,
      presentation_rect: [0, 0, 470, 169],
      rounded: 4,
    }),
    box('bg_scope', 'panel', {
      background: 1,
      bgcolor: COLORS.panel,
      border: 1,
      bordercolor: COLORS.border,
      mode: 0,
      numinlets: 1,
      numoutlets: 0,
      patching_rect: [150, 20, 120, 40],
      presentation: 1,
      presentation_rect: [10, 34, 218, 96],
      rounded: 4,
    }),
    box('bg_controls', 'panel', {
      background: 1,
      bgcolor: COLORS.panel,
      border: 1,
      bordercolor: COLORS.border,
      mode: 0,
      numinlets: 1,
      numoutlets: 0,
      patching_rect: [280, 20, 120, 40],
      presentation: 1,
      presentation_rect: [236, 34, 224, 96],
      rounded: 4,
    }),

    // =========================================================================
    // HEADER (Wordmark, Status Pill, Active Space & RT60 Readout)
    // =========================================================================
    box('lbl_brand', 'comment', {
      fontface: 1,
      fontname: 'Ableton Sans Bold',
      fontsize: 11.0,
      numinlets: 1,
      numoutlets: 0,
      patching_rect: [20, 72, 110, 20],
      presentation: 1,
      presentation_rect: [10, 8, 92, 20],
      text: 'SPACEPRINT',
      textcolor: COLORS.ink,
    }),
    box('lbl_status', 'comment', {
      bgcolor: COLORS.tealBg,
      fontface: 1,
      fontname: 'Ableton Sans Medium',
      fontsize: 9.5,
      numinlets: 1,
      numoutlets: 0,
      patching_rect: [140, 72, 200, 18],
      presentation: 1,
      presentation_rect: [106, 9, 174, 18],
      text: '● STARTING RECEIVER...',
      textcolor: COLORS.teal,
    }),
    box('lbl_space_name', 'comment', {
      fontface: 1,
      fontname: 'Ableton Sans Medium',
      fontsize: 10.0,
      numinlets: 1,
      numoutlets: 0,
      patching_rect: [350, 72, 190, 18],
      presentation: 1,
      presentation_rect: [286, 9, 174, 18],
      text: 'WAITING FOR BEAM · --s',
      textcolor: COLORS.mutedInk,
      textjustification: 2,
    }),

    // =========================================================================
    // WAVEFORM DISPLAY & FOOTER ACTIONS
    // =========================================================================
    box('ui_waveform', 'waveform~', {
      bgcolor: COLORS.panel,
      buffername: '#0_sp_ir',
      grid: 1,
      gridcolor: COLORS.border,
      numinlets: 5,
      numoutlets: 6,
      outlettype: ['float', 'float', 'float', 'float', 'list', ''],
      patching_rect: [20, 105, 220, 70],
      presentation: 1,
      presentation_rect: [14, 38, 210, 88],
      selectioncolor: [0.122, 0.616, 0.545, 0.2],
      waveformcolor: COLORS.orange,
    }),
    box('btn_open_folder', 'live.text', {
      activebgcolor: COLORS.panel,
      activebgoncolor: COLORS.orange,
      activetextcolor: COLORS.ink,
      activetextoncolor: COLORS.white,
      bgcolor: COLORS.panel,
      bordercolor: COLORS.border,
      fontname: 'Ableton Sans Medium',
      fontsize: 9.0,
      mode: 0,
      numinlets: 1,
      numoutlets: 2,
      outlettype: ['', ''],
      parameter_enable: 1,
      patching_rect: [20, 190, 95, 20],
      presentation: 1,
      presentation_rect: [10, 138, 94, 21],
      saved_attribute_attributes: {
        valueof: {
          parameter_enum: ['val1', 'val2'],
          parameter_longname: 'Open IR Folder',
          parameter_mmax: 1,
          parameter_shortname: 'IR FOLDER',
          parameter_type: 2,
        },
      },
      text: 'OPEN IR FOLDER',
      textcolor: COLORS.ink,
      varname: 'open_ir_folder',
    }),
    box('btn_restart', 'live.text', {
      activebgcolor: COLORS.panel,
      activebgoncolor: COLORS.darkBtn,
      activetextcolor: COLORS.ink,
      activetextoncolor: COLORS.white,
      bgcolor: COLORS.panel,
      bordercolor: COLORS.border,
      fontname: 'Ableton Sans Medium',
      fontsize: 9.0,
      mode: 0,
      numinlets: 1,
      numoutlets: 2,
      outlettype: ['', ''],
      parameter_enable: 1,
      patching_rect: [125, 190, 85, 20],
      presentation: 1,
      presentation_rect: [110, 138, 76, 21],
      saved_attribute_attributes: {
        valueof: {
          parameter_enum: ['val1', 'val2'],
          parameter_longname: 'Restart Beam Server',
          parameter_mmax: 1,
          parameter_shortname: 'REBOOT',
          parameter_type: 2,
        },
      },
      text: 'REBOOT LAN',
      textcolor: COLORS.ink,
      varname: 'restart_lan',
    }),
    box('btn_mono', 'live.text', {
      activebgcolor: COLORS.panel,
      activebgoncolor: COLORS.orange,
      activetextcolor: COLORS.ink,
      activetextoncolor: COLORS.white,
      bgcolor: COLORS.panel,
      bordercolor: COLORS.border,
      fontname: 'Ableton Sans Medium',
      fontsize: 9.0,
      mode: 1,
      numinlets: 1,
      numoutlets: 2,
      outlettype: ['', ''],
      parameter_enable: 1,
      patching_rect: [220, 190, 80, 20],
      presentation: 1,
      presentation_rect: [192, 138, 86, 21],
      saved_attribute_attributes: {
        valueof: {
          parameter_enum: ['STEREO', 'MONO CHK'],
          parameter_longname: 'Mono Check',
          parameter_mmax: 1,
          parameter_shortname: 'MONO CHK',
          parameter_type: 2,
        },
      },
      text: 'MONO CHK',
      textcolor: COLORS.ink,
      texton: 'MONO ON',
      varname: 'mono_check',
    }),
    box('lbl_hint', 'comment', {
      fontname: 'Ableton Sans Medium',
      fontsize: 9.0,
      numinlets: 1,
      numoutlets: 0,
      patching_rect: [310, 190, 170, 18],
      presentation: 1,
      presentation_rect: [284, 140, 176, 18],
      text: 'IRs saved to User Library/Spaceprint IRs',
      textcolor: COLORS.mutedInk,
      textjustification: 2,
    }),

    // =========================================================================
    // TACTILE DIALS (Dry/Wet, Pre-Delay, Hi Damp, Width, Out Gain)
    // =========================================================================
    box('dial_mix', 'live.dial', {
      activedialcolor: COLORS.orange,
      activeneedlecolor: COLORS.ink,
      dialcolor: COLORS.border,
      numinlets: 1,
      numoutlets: 2,
      outlettype: ['', 'float'],
      parameter_enable: 1,
      patching_rect: [30, 240, 44, 48],
      presentation: 1,
      presentation_rect: [242, 56, 42, 48],
      saved_attribute_attributes: {
        valueof: {
          parameter_initial: [35.0],
          parameter_initial_enable: 1,
          parameter_longname: 'Dry/Wet',
          parameter_mmax: 100.0,
          parameter_mmin: 0.0,
          parameter_shortname: 'MIX',
          parameter_type: 0,
          parameter_unitstyle: 5,
        },
      },
      textcolor: COLORS.ink,
      varname: 'mix',
    }),
    box('dial_predelay', 'live.dial', {
      activedialcolor: COLORS.teal,
      activeneedlecolor: COLORS.ink,
      dialcolor: COLORS.border,
      numinlets: 1,
      numoutlets: 2,
      outlettype: ['', 'float'],
      parameter_enable: 1,
      patching_rect: [85, 240, 44, 48],
      presentation: 1,
      presentation_rect: [285, 56, 42, 48],
      saved_attribute_attributes: {
        valueof: {
          parameter_initial: [10.0],
          parameter_initial_enable: 1,
          parameter_longname: 'Pre-Delay',
          parameter_mmax: 150.0,
          parameter_mmin: 0.0,
          parameter_shortname: 'PRE-DLY',
          parameter_type: 0,
          parameter_unitstyle: 2,
        },
      },
      textcolor: COLORS.ink,
      varname: 'predelay',
    }),
    box('dial_damp', 'live.dial', {
      activedialcolor: COLORS.orange,
      activeneedlecolor: COLORS.ink,
      dialcolor: COLORS.border,
      numinlets: 1,
      numoutlets: 2,
      outlettype: ['', 'float'],
      parameter_enable: 1,
      patching_rect: [140, 240, 44, 48],
      presentation: 1,
      presentation_rect: [328, 56, 42, 48],
      saved_attribute_attributes: {
        valueof: {
          parameter_exponent: 3.0,
          parameter_initial: [14000.0],
          parameter_initial_enable: 1,
          parameter_longname: 'High Damp',
          parameter_mmax: 20000.0,
          parameter_mmin: 400.0,
          parameter_shortname: 'HI DAMP',
          parameter_type: 0,
          parameter_unitstyle: 3,
        },
      },
      textcolor: COLORS.ink,
      varname: 'hi_damp',
    }),
    box('dial_width', 'live.dial', {
      activedialcolor: COLORS.teal,
      activeneedlecolor: COLORS.ink,
      dialcolor: COLORS.border,
      numinlets: 1,
      numoutlets: 2,
      outlettype: ['', 'float'],
      parameter_enable: 1,
      patching_rect: [195, 240, 44, 48],
      presentation: 1,
      presentation_rect: [371, 56, 42, 48],
      saved_attribute_attributes: {
        valueof: {
          parameter_initial: [100.0],
          parameter_initial_enable: 1,
          parameter_longname: 'Stereo Width',
          parameter_mmax: 200.0,
          parameter_mmin: 0.0,
          parameter_shortname: 'WIDTH',
          parameter_type: 0,
          parameter_unitstyle: 5,
        },
      },
      textcolor: COLORS.ink,
      varname: 'stereo_width',
    }),
    box('dial_gain', 'live.dial', {
      activedialcolor: COLORS.ink,
      activeneedlecolor: COLORS.ink,
      dialcolor: COLORS.border,
      numinlets: 1,
      numoutlets: 2,
      outlettype: ['', 'float'],
      parameter_enable: 1,
      patching_rect: [250, 240, 44, 48],
      presentation: 1,
      presentation_rect: [414, 56, 42, 48],
      saved_attribute_attributes: {
        valueof: {
          parameter_initial: [0.0],
          parameter_initial_enable: 1,
          parameter_longname: 'Wet Gain',
          parameter_mmax: 12.0,
          parameter_mmin: -24.0,
          parameter_shortname: 'WET dB',
          parameter_type: 0,
          parameter_unitstyle: 4,
        },
      },
      textcolor: COLORS.ink,
      varname: 'wet_gain',
    }),

    // =========================================================================
    // NODE FOR MAX SERVER + MESSAGE ROUTING
    // =========================================================================
    box('n4m_server', 'newobj', {
      numinlets: 1,
      numoutlets: 2,
      outlettype: ['', ''],
      patching_rect: [420, 250, 180, 22],
      saved_object_attributes: {
        autostart: 1,
        defer: 0,
        watch: 0,
      },
      text: 'node.script server.js @autostart 1',
    }),
    box('msg_start', 'message', {
      numinlets: 2,
      numoutlets: 1,
      outlettype: [''],
      patching_rect: [420, 215, 70, 22],
      text: 'script start',
    }),
    box('msg_open_folder', 'message', {
      numinlets: 2,
      numoutlets: 1,
      outlettype: [''],
      patching_rect: [500, 215, 80, 22],
      text: 'open_folder',
    }),
    box('route_n4m', 'newobj', {
      numinlets: 4,
      numoutlets: 4,
      outlettype: ['', '', '', ''],
      patching_rect: [420, 285, 220, 22],
      text: 'route status load_ir library_count',
    }),

    // Status formatting -> lbl_status
    box('unpack_status', 'newobj', {
      numinlets: 1,
      numoutlets: 4,
      outlettype: ['', 'int', '', ''],
      patching_rect: [420, 320, 115, 22],
      text: 'unpack s 0 s s',
    }),
    box('sprintf_status', 'newobj', {
      numinlets: 2,
      numoutlets: 1,
      outlettype: [''],
      patching_rect: [420, 355, 195, 22],
      text: 'sprintf set ● LIVE · %s:%ld',
    }),

    // Load IR -> buffer~ + multiconvolve~ + UI label
    box('unpack_ir', 'newobj', {
      numinlets: 1,
      numoutlets: 4,
      outlettype: ['', 'int', '', 'float'],
      patching_rect: [635, 320, 130, 22],
      text: 'unpack s 2 s 0.',
    }),
    box('sprintf_space_lbl', 'newobj', {
      numinlets: 2,
      numoutlets: 1,
      outlettype: [''],
      patching_rect: [730, 355, 165, 22],
      text: 'sprintf set %s · %.2fs',
    }),
    box('prep_replace', 'newobj', {
      numinlets: 1,
      numoutlets: 1,
      outlettype: [''],
      patching_rect: [635, 355, 90, 22],
      text: 'prepend replace',
    }),
    box('ir_buffer', 'newobj', {
      numinlets: 1,
      numoutlets: 2,
      outlettype: ['float', 'bang'],
      patching_rect: [635, 395, 140, 22],
      text: 'buffer~ #0_sp_ir 10000 2',
    }),
    box('sel_ch', 'newobj', {
      numinlets: 2,
      numoutlets: 2,
      outlettype: ['bang', 'bang'],
      patching_rect: [790, 425, 45, 22],
      text: 'sel 1',
    }),
    box('int_ch', 'newobj', {
      numinlets: 2,
      numoutlets: 1,
      outlettype: ['int'],
      patching_rect: [790, 395, 35, 22],
      text: 'i 2',
    }),
    box('msg_set_mono', 'message', {
      numinlets: 2,
      numoutlets: 1,
      outlettype: [''],
      patching_rect: [680, 460, 230, 22],
      text: 'clear, set 1 1 #0_sp_ir 1, set 2 2 #0_sp_ir 1',
    }),
    box('msg_set_stereo', 'message', {
      numinlets: 2,
      numoutlets: 1,
      outlettype: [''],
      patching_rect: [680, 490, 230, 22],
      text: 'clear, set 1 1 #0_sp_ir 1, set 2 2 #0_sp_ir 2',
    }),

    // =========================================================================
    // AUDIO SIGNAL PATH
    // =========================================================================
    box('audio_in', 'newobj', {
      numinlets: 2,
      numoutlets: 2,
      outlettype: ['signal', 'signal'],
      patching_rect: [30, 340, 60, 22],
      text: 'plugin~',
    }),
    // Pre-delay tapin~/tapout~ L & R
    box('tapin_l', 'newobj', {
      numinlets: 1,
      numoutlets: 1,
      outlettype: ['tapconnect'],
      patching_rect: [110, 385, 72, 22],
      text: 'tapin~ 200',
    }),
    box('tapin_r', 'newobj', {
      numinlets: 1,
      numoutlets: 1,
      outlettype: ['tapconnect'],
      patching_rect: [195, 385, 72, 22],
      text: 'tapin~ 200',
    }),
    box('tapout_l', 'newobj', {
      numinlets: 1,
      numoutlets: 1,
      outlettype: ['signal'],
      patching_rect: [110, 420, 72, 22],
      text: 'tapout~ 10',
    }),
    box('tapout_r', 'newobj', {
      numinlets: 1,
      numoutlets: 1,
      outlettype: ['signal'],
      patching_rect: [195, 420, 72, 22],
      text: 'tapout~ 10',
    }),
    // HISSTools zero-latency stereo convolution engine
    box('convolver', 'newobj', {
      numinlets: 2,
      numoutlets: 2,
      outlettype: ['signal', 'signal'],
      patching_rect: [110, 465, 145, 22],
      text: 'multiconvolve~ 2 2 zero',
    }),
    // High-frequency damping on wet signal
    box('damp_l', 'newobj', {
      numinlets: 2,
      numoutlets: 1,
      outlettype: ['signal'],
      patching_rect: [110, 505, 95, 22],
      text: 'onepole~ 14000.',
    }),
    box('damp_r', 'newobj', {
      numinlets: 2,
      numoutlets: 1,
      outlettype: ['signal'],
      patching_rect: [215, 505, 95, 22],
      text: 'onepole~ 14000.',
    }),
    // M/S Stereo Width + Mono Check
    box('ms_mid', 'newobj', {
      numinlets: 2,
      numoutlets: 1,
      outlettype: ['signal'],
      patching_rect: [110, 550, 35, 22],
      text: '+~',
    }),
    box('ms_mid_half', 'newobj', {
      numinlets: 2,
      numoutlets: 1,
      outlettype: ['signal'],
      patching_rect: [110, 580, 45, 22],
      text: '*~ 0.5',
    }),
    box('ms_side', 'newobj', {
      numinlets: 2,
      numoutlets: 1,
      outlettype: ['signal'],
      patching_rect: [185, 550, 35, 22],
      text: '-~',
    }),
    box('ms_side_half', 'newobj', {
      numinlets: 2,
      numoutlets: 1,
      outlettype: ['signal'],
      patching_rect: [185, 580, 45, 22],
      text: '*~ 0.5',
    }),
    box('width_scale', 'newobj', {
      numinlets: 2,
      numoutlets: 1,
      outlettype: ['float'],
      patching_rect: [260, 545, 50, 22],
      text: '* 0.01',
    }),
    box('mono_invert', 'newobj', {
      numinlets: 2,
      numoutlets: 1,
      outlettype: ['int'],
      patching_rect: [320, 545, 45, 22],
      text: '== 0',
    }),
    box('width_gate', 'newobj', {
      numinlets: 2,
      numoutlets: 1,
      outlettype: ['float'],
      patching_rect: [260, 580, 50, 22],
      text: '* 1.',
    }),
    box('ms_side_scaled', 'newobj', {
      numinlets: 2,
      numoutlets: 1,
      outlettype: ['signal'],
      patching_rect: [185, 615, 50, 22],
      text: '*~ 1.',
    }),
    box('wet_l_ms', 'newobj', {
      numinlets: 2,
      numoutlets: 1,
      outlettype: ['signal'],
      patching_rect: [110, 650, 35, 22],
      text: '+~',
    }),
    box('wet_r_ms', 'newobj', {
      numinlets: 2,
      numoutlets: 1,
      outlettype: ['signal'],
      patching_rect: [185, 650, 35, 22],
      text: '-~',
    }),
    // Wet dB Gain
    box('dbtoa_wet', 'newobj', {
      numinlets: 1,
      numoutlets: 1,
      outlettype: [''],
      patching_rect: [275, 650, 45, 22],
      text: 'dbtoa',
    }),
    box('wet_gain_l', 'newobj', {
      numinlets: 2,
      numoutlets: 1,
      outlettype: ['signal'],
      patching_rect: [110, 685, 45, 22],
      text: '*~ 1.',
    }),
    box('wet_gain_r', 'newobj', {
      numinlets: 2,
      numoutlets: 1,
      outlettype: ['signal'],
      patching_rect: [185, 685, 45, 22],
      text: '*~ 1.',
    }),
    // Dry/Wet Mix
    box('mix_norm', 'newobj', {
      numinlets: 2,
      numoutlets: 1,
      outlettype: ['float'],
      patching_rect: [330, 685, 50, 22],
      text: '* 0.01',
    }),
    box('dry_inv', 'newobj', {
      numinlets: 2,
      numoutlets: 1,
      outlettype: ['float'],
      patching_rect: [390, 685, 45, 22],
      text: '!- 1.',
    }),
    box('dry_mul_l', 'newobj', {
      numinlets: 2,
      numoutlets: 1,
      outlettype: ['signal'],
      patching_rect: [20, 725, 45, 22],
      text: '*~ 0.65',
    }),
    box('dry_mul_r', 'newobj', {
      numinlets: 2,
      numoutlets: 1,
      outlettype: ['signal'],
      patching_rect: [70, 725, 45, 22],
      text: '*~ 0.65',
    }),
    box('wet_mul_l', 'newobj', {
      numinlets: 2,
      numoutlets: 1,
      outlettype: ['signal'],
      patching_rect: [130, 725, 45, 22],
      text: '*~ 0.35',
    }),
    box('wet_mul_r', 'newobj', {
      numinlets: 2,
      numoutlets: 1,
      outlettype: ['signal'],
      patching_rect: [185, 725, 45, 22],
      text: '*~ 0.35',
    }),
    box('sum_l', 'newobj', {
      numinlets: 2,
      numoutlets: 1,
      outlettype: ['signal'],
      patching_rect: [45, 765, 35, 22],
      text: '+~',
    }),
    box('sum_r', 'newobj', {
      numinlets: 2,
      numoutlets: 1,
      outlettype: ['signal'],
      patching_rect: [130, 765, 35, 22],
      text: '+~',
    }),
    box('audio_out', 'newobj', {
      numinlets: 2,
      numoutlets: 0,
      patching_rect: [45, 805, 65, 22],
      text: 'plugout~',
    }),
  ];

  const lines = [
    // UI -> Node for Max
    patchline('btn_restart', 0, 'msg_start', 0),
    patchline('msg_start', 0, 'n4m_server', 0),
    patchline('btn_open_folder', 0, 'msg_open_folder', 0),
    patchline('msg_open_folder', 0, 'n4m_server', 0),

    // Node for Max -> Route
    patchline('n4m_server', 0, 'route_n4m', 0),

    // Status -> UI
    patchline('route_n4m', 0, 'unpack_status', 0),
    patchline('unpack_status', 2, 'sprintf_status', 0), // ip
    patchline('unpack_status', 1, 'sprintf_status', 1), // port
    patchline('sprintf_status', 0, 'lbl_status', 0),

    // Load IR -> buffer~ + multiconvolve~ + UI label
    patchline('route_n4m', 1, 'unpack_ir', 0),
    patchline('unpack_ir', 0, 'prep_replace', 0),
    patchline('prep_replace', 0, 'ir_buffer', 0),
    patchline('unpack_ir', 1, 'int_ch', 1),
    patchline('ir_buffer', 1, 'int_ch', 0), // bang when WAV finished loading
    patchline('int_ch', 0, 'sel_ch', 0),
    patchline('sel_ch', 0, 'msg_set_mono', 0),
    patchline('sel_ch', 1, 'msg_set_stereo', 0),
    patchline('msg_set_mono', 0, 'convolver', 0),
    patchline('msg_set_stereo', 0, 'convolver', 0),
    patchline('unpack_ir', 2, 'sprintf_space_lbl', 0),
    patchline('unpack_ir', 3, 'sprintf_space_lbl', 1),
    patchline('sprintf_space_lbl', 0, 'lbl_space_name', 0),

    // Audio Dry Path
    patchline('audio_in', 0, 'dry_mul_l', 0),
    patchline('audio_in', 1, 'dry_mul_r', 0),

    // Audio Wet Path: Pre-delay -> multiconvolve~ -> Hi Damp
    patchline('audio_in', 0, 'tapin_l', 0),
    patchline('audio_in', 1, 'tapin_r', 0),
    patchline('tapin_l', 0, 'tapout_l', 0),
    patchline('tapin_r', 0, 'tapout_r', 0),
    patchline('dial_predelay', 0, 'tapout_l', 0),
    patchline('dial_predelay', 0, 'tapout_r', 0),
    patchline('tapout_l', 0, 'convolver', 0),
    patchline('tapout_r', 0, 'convolver', 1),
    patchline('convolver', 0, 'damp_l', 0),
    patchline('convolver', 1, 'damp_r', 0),
    patchline('dial_damp', 0, 'damp_l', 1),
    patchline('dial_damp', 0, 'damp_r', 1),

    // M/S Stereo Width & Mono Check
    patchline('damp_l', 0, 'ms_mid', 0),
    patchline('damp_r', 0, 'ms_mid', 1),
    patchline('ms_mid', 0, 'ms_mid_half', 0),
    patchline('damp_l', 0, 'ms_side', 0),
    patchline('damp_r', 0, 'ms_side', 1),
    patchline('ms_side', 0, 'ms_side_half', 0),

    patchline('dial_width', 0, 'width_scale', 0),
    patchline('width_scale', 0, 'width_gate', 0),
    patchline('btn_mono', 0, 'mono_invert', 0),
    patchline('mono_invert', 0, 'width_gate', 1),
    patchline('width_gate', 0, 'ms_side_scaled', 1),
    patchline('ms_side_half', 0, 'ms_side_scaled', 0),

    patchline('ms_mid_half', 0, 'wet_l_ms', 0),
    patchline('ms_side_scaled', 0, 'wet_l_ms', 1),
    patchline('ms_mid_half', 0, 'wet_r_ms', 0),
    patchline('ms_side_scaled', 0, 'wet_r_ms', 1),

    // Wet Gain
    patchline('dial_gain', 0, 'dbtoa_wet', 0),
    patchline('wet_l_ms', 0, 'wet_gain_l', 0),
    patchline('wet_r_ms', 0, 'wet_gain_r', 0),
    patchline('dbtoa_wet', 0, 'wet_gain_l', 1),
    patchline('dbtoa_wet', 0, 'wet_gain_r', 1),

    // Dry / Wet Blend -> Output
    patchline('dial_mix', 0, 'mix_norm', 0),
    patchline('mix_norm', 0, 'dry_inv', 0),
    patchline('mix_norm', 0, 'wet_mul_l', 1),
    patchline('mix_norm', 0, 'wet_mul_r', 1),
    patchline('dry_inv', 0, 'dry_mul_l', 1),
    patchline('dry_inv', 0, 'dry_mul_r', 1),

    patchline('wet_gain_l', 0, 'wet_mul_l', 0),
    patchline('wet_gain_r', 0, 'wet_mul_r', 0),
    patchline('dry_mul_l', 0, 'sum_l', 0),
    patchline('wet_mul_l', 0, 'sum_l', 1),
    patchline('dry_mul_r', 0, 'sum_r', 0),
    patchline('wet_mul_r', 0, 'sum_r', 1),
    patchline('sum_l', 0, 'audio_out', 0),
    patchline('sum_r', 0, 'audio_out', 1),
  ];

  return {
    patcher: {
      fileversion: 1,
      appversion: {
        major: 8,
        minor: 6,
        revision: 2,
        architecture: 'x64',
        modernui: 1,
      },
      classnamespace: 'box',
      rect: [100.0, 100.0, 960.0, 860.0],
      openinpresentation: 1,
      devicewidth: 470.0,
      description: 'Spaceprint Wireless Impulse Response Convolution Receiver for Ableton Live 12',
      digest: 'Receives beamed IRs from Spaceprint iPad app over LAN and loads into zero-latency convolution.',
      boxes,
      lines,
      parameters: {
        'obj-dial_mix': ['Dry/Wet', 'MIX', 0],
        'obj-dial_predelay': ['Pre-Delay', 'PRE-DLY', 0],
        'obj-dial_damp': ['High Damp', 'HI DAMP', 0],
        'obj-dial_width': ['Stereo Width', 'WIDTH', 0],
        'obj-dial_gain': ['Wet Gain', 'WET dB', 0],
        'obj-btn_mono': ['Mono Check', 'MONO CHK', 0],
      },
      dependency_cache: [
        {
          name: 'server.js',
          bootpath: '.',
          type: 'TEXT',
          implicit: 1,
        },
      ],
      autosave: 0,
    },
  };
}

function wrapAmxd(patcherJson, deviceType = 'aaaa') {
  const jsonBuf = Buffer.from(JSON.stringify(patcherJson, null, '\t') + '\n', 'utf8');
  const header = Buffer.alloc(32);

  // Standard uncompressed Ableton Max for Live binary wrapper:
  // 'ampf' + uint32(4) + deviceType ('aaaa' = Audio Effect)
  // 'meta' + uint32(4) + uint32(0)
  // 'ptch' + uint32(jsonBuf.length)
  header.write('ampf', 0, 'ascii');
  header.writeUInt32LE(4, 4);
  header.write(deviceType, 8, 'ascii');
  header.write('meta', 12, 'ascii');
  header.writeUInt32LE(4, 16);
  header.writeUInt32LE(0, 20);
  header.write('ptch', 24, 'ascii');
  header.writeUInt32LE(jsonBuf.length, 28);

  return Buffer.concat([header, jsonBuf]);
}

function build() {
  const patcher = buildPatcher();
  const outDir = __dirname;
  const maxpatPath = path.join(outDir, 'Spaceprint Receiver.maxpat');
  const amxdPath = path.join(outDir, 'Spaceprint Receiver.amxd');

  fs.writeFileSync(maxpatPath, JSON.stringify(patcher, null, 2) + '\n', 'utf8');
  const amxdBuf = wrapAmxd(patcher, 'aaaa');
  fs.writeFileSync(amxdPath, amxdBuf);

  console.log(`Built ${path.basename(maxpatPath)} and ${path.basename(amxdPath)} (${amxdBuf.length} bytes)`);
  return { maxpatPath, amxdPath, size: amxdBuf.length };
}

if (require.main === module) {
  build();
}

module.exports = { build, buildPatcher, wrapAmxd };
