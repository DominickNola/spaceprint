{
  "patcher": {
    "fileversion": 1,
    "appversion": {
      "major": 8,
      "minor": 6,
      "revision": 2,
      "architecture": "x64",
      "modernui": 1
    },
    "classnamespace": "box",
    "rect": [
      100,
      100,
      960,
      860
    ],
    "openinpresentation": 1,
    "devicewidth": 470,
    "description": "Spaceprint Wireless Impulse Response Convolution Receiver for Ableton Live 12",
    "digest": "Receives beamed IRs from Spaceprint iPad app over LAN and loads into zero-latency convolution.",
    "boxes": [
      {
        "box": {
          "id": "bg_chassis",
          "maxclass": "panel",
          "background": 1,
          "bgcolor": [
            0.937,
            0.937,
            0.914,
            1
          ],
          "border": 1,
          "bordercolor": [
            0.808,
            0.804,
            0.769,
            1
          ],
          "mode": 0,
          "numinlets": 1,
          "numoutlets": 0,
          "patching_rect": [
            20,
            20,
            120,
            40
          ],
          "presentation": 1,
          "presentation_rect": [
            0,
            0,
            470,
            169
          ],
          "rounded": 4
        }
      },
      {
        "box": {
          "id": "bg_scope",
          "maxclass": "panel",
          "background": 1,
          "bgcolor": [
            0.969,
            0.969,
            0.953,
            1
          ],
          "border": 1,
          "bordercolor": [
            0.808,
            0.804,
            0.769,
            1
          ],
          "mode": 0,
          "numinlets": 1,
          "numoutlets": 0,
          "patching_rect": [
            150,
            20,
            120,
            40
          ],
          "presentation": 1,
          "presentation_rect": [
            10,
            34,
            218,
            96
          ],
          "rounded": 4
        }
      },
      {
        "box": {
          "id": "bg_controls",
          "maxclass": "panel",
          "background": 1,
          "bgcolor": [
            0.969,
            0.969,
            0.953,
            1
          ],
          "border": 1,
          "bordercolor": [
            0.808,
            0.804,
            0.769,
            1
          ],
          "mode": 0,
          "numinlets": 1,
          "numoutlets": 0,
          "patching_rect": [
            280,
            20,
            120,
            40
          ],
          "presentation": 1,
          "presentation_rect": [
            236,
            34,
            224,
            96
          ],
          "rounded": 4
        }
      },
      {
        "box": {
          "id": "lbl_brand",
          "maxclass": "comment",
          "fontface": 1,
          "fontname": "Ableton Sans Bold",
          "fontsize": 11,
          "numinlets": 1,
          "numoutlets": 0,
          "patching_rect": [
            20,
            72,
            110,
            20
          ],
          "presentation": 1,
          "presentation_rect": [
            10,
            8,
            92,
            20
          ],
          "text": "SPACEPRINT",
          "textcolor": [
            0.145,
            0.149,
            0.157,
            1
          ]
        }
      },
      {
        "box": {
          "id": "lbl_status",
          "maxclass": "comment",
          "bgcolor": [
            0.855,
            0.949,
            0.925,
            1
          ],
          "fontface": 1,
          "fontname": "Ableton Sans Medium",
          "fontsize": 9.5,
          "numinlets": 1,
          "numoutlets": 0,
          "patching_rect": [
            140,
            72,
            200,
            18
          ],
          "presentation": 1,
          "presentation_rect": [
            106,
            9,
            174,
            18
          ],
          "text": "● STARTING RECEIVER...",
          "textcolor": [
            0.122,
            0.616,
            0.545,
            1
          ]
        }
      },
      {
        "box": {
          "id": "lbl_space_name",
          "maxclass": "comment",
          "fontface": 1,
          "fontname": "Ableton Sans Medium",
          "fontsize": 10,
          "numinlets": 1,
          "numoutlets": 0,
          "patching_rect": [
            350,
            72,
            190,
            18
          ],
          "presentation": 1,
          "presentation_rect": [
            286,
            9,
            174,
            18
          ],
          "text": "WAITING FOR BEAM · --s",
          "textcolor": [
            0.443,
            0.447,
            0.431,
            1
          ],
          "textjustification": 2
        }
      },
      {
        "box": {
          "id": "ui_waveform",
          "maxclass": "waveform~",
          "bgcolor": [
            0.969,
            0.969,
            0.953,
            1
          ],
          "buffername": "#0_sp_ir",
          "grid": 1,
          "gridcolor": [
            0.808,
            0.804,
            0.769,
            1
          ],
          "numinlets": 5,
          "numoutlets": 6,
          "outlettype": [
            "float",
            "float",
            "float",
            "float",
            "list",
            ""
          ],
          "patching_rect": [
            20,
            105,
            220,
            70
          ],
          "presentation": 1,
          "presentation_rect": [
            14,
            38,
            210,
            88
          ],
          "selectioncolor": [
            0.122,
            0.616,
            0.545,
            0.2
          ],
          "waveformcolor": [
            0.949,
            0.329,
            0.106,
            1
          ]
        }
      },
      {
        "box": {
          "id": "btn_open_folder",
          "maxclass": "live.text",
          "activebgcolor": [
            0.969,
            0.969,
            0.953,
            1
          ],
          "activebgoncolor": [
            0.949,
            0.329,
            0.106,
            1
          ],
          "activetextcolor": [
            0.145,
            0.149,
            0.157,
            1
          ],
          "activetextoncolor": [
            1,
            1,
            1,
            1
          ],
          "bgcolor": [
            0.969,
            0.969,
            0.953,
            1
          ],
          "bordercolor": [
            0.808,
            0.804,
            0.769,
            1
          ],
          "fontname": "Ableton Sans Medium",
          "fontsize": 9,
          "mode": 0,
          "numinlets": 1,
          "numoutlets": 2,
          "outlettype": [
            "",
            ""
          ],
          "parameter_enable": 1,
          "patching_rect": [
            20,
            190,
            95,
            20
          ],
          "presentation": 1,
          "presentation_rect": [
            10,
            138,
            94,
            21
          ],
          "saved_attribute_attributes": {
            "valueof": {
              "parameter_enum": [
                "val1",
                "val2"
              ],
              "parameter_longname": "Open IR Folder",
              "parameter_mmax": 1,
              "parameter_shortname": "IR FOLDER",
              "parameter_type": 2
            }
          },
          "text": "OPEN IR FOLDER",
          "textcolor": [
            0.145,
            0.149,
            0.157,
            1
          ],
          "varname": "open_ir_folder"
        }
      },
      {
        "box": {
          "id": "btn_restart",
          "maxclass": "live.text",
          "activebgcolor": [
            0.969,
            0.969,
            0.953,
            1
          ],
          "activebgoncolor": [
            0.165,
            0.169,
            0.176,
            1
          ],
          "activetextcolor": [
            0.145,
            0.149,
            0.157,
            1
          ],
          "activetextoncolor": [
            1,
            1,
            1,
            1
          ],
          "bgcolor": [
            0.969,
            0.969,
            0.953,
            1
          ],
          "bordercolor": [
            0.808,
            0.804,
            0.769,
            1
          ],
          "fontname": "Ableton Sans Medium",
          "fontsize": 9,
          "mode": 0,
          "numinlets": 1,
          "numoutlets": 2,
          "outlettype": [
            "",
            ""
          ],
          "parameter_enable": 1,
          "patching_rect": [
            125,
            190,
            85,
            20
          ],
          "presentation": 1,
          "presentation_rect": [
            110,
            138,
            76,
            21
          ],
          "saved_attribute_attributes": {
            "valueof": {
              "parameter_enum": [
                "val1",
                "val2"
              ],
              "parameter_longname": "Restart Beam Server",
              "parameter_mmax": 1,
              "parameter_shortname": "REBOOT",
              "parameter_type": 2
            }
          },
          "text": "REBOOT LAN",
          "textcolor": [
            0.145,
            0.149,
            0.157,
            1
          ],
          "varname": "restart_lan"
        }
      },
      {
        "box": {
          "id": "btn_mono",
          "maxclass": "live.text",
          "activebgcolor": [
            0.969,
            0.969,
            0.953,
            1
          ],
          "activebgoncolor": [
            0.949,
            0.329,
            0.106,
            1
          ],
          "activetextcolor": [
            0.145,
            0.149,
            0.157,
            1
          ],
          "activetextoncolor": [
            1,
            1,
            1,
            1
          ],
          "bgcolor": [
            0.969,
            0.969,
            0.953,
            1
          ],
          "bordercolor": [
            0.808,
            0.804,
            0.769,
            1
          ],
          "fontname": "Ableton Sans Medium",
          "fontsize": 9,
          "mode": 1,
          "numinlets": 1,
          "numoutlets": 2,
          "outlettype": [
            "",
            ""
          ],
          "parameter_enable": 1,
          "patching_rect": [
            220,
            190,
            80,
            20
          ],
          "presentation": 1,
          "presentation_rect": [
            192,
            138,
            86,
            21
          ],
          "saved_attribute_attributes": {
            "valueof": {
              "parameter_enum": [
                "STEREO",
                "MONO CHK"
              ],
              "parameter_longname": "Mono Check",
              "parameter_mmax": 1,
              "parameter_shortname": "MONO CHK",
              "parameter_type": 2
            }
          },
          "text": "MONO CHK",
          "textcolor": [
            0.145,
            0.149,
            0.157,
            1
          ],
          "texton": "MONO ON",
          "varname": "mono_check"
        }
      },
      {
        "box": {
          "id": "lbl_hint",
          "maxclass": "comment",
          "fontname": "Ableton Sans Medium",
          "fontsize": 9,
          "numinlets": 1,
          "numoutlets": 0,
          "patching_rect": [
            310,
            190,
            170,
            18
          ],
          "presentation": 1,
          "presentation_rect": [
            284,
            140,
            176,
            18
          ],
          "text": "IRs saved to User Library/Spaceprint IRs",
          "textcolor": [
            0.443,
            0.447,
            0.431,
            1
          ],
          "textjustification": 2
        }
      },
      {
        "box": {
          "id": "dial_mix",
          "maxclass": "live.dial",
          "activedialcolor": [
            0.949,
            0.329,
            0.106,
            1
          ],
          "activeneedlecolor": [
            0.145,
            0.149,
            0.157,
            1
          ],
          "dialcolor": [
            0.808,
            0.804,
            0.769,
            1
          ],
          "numinlets": 1,
          "numoutlets": 2,
          "outlettype": [
            "",
            "float"
          ],
          "parameter_enable": 1,
          "patching_rect": [
            30,
            240,
            44,
            48
          ],
          "presentation": 1,
          "presentation_rect": [
            242,
            56,
            42,
            48
          ],
          "saved_attribute_attributes": {
            "valueof": {
              "parameter_initial": [
                35
              ],
              "parameter_initial_enable": 1,
              "parameter_longname": "Dry/Wet",
              "parameter_mmax": 100,
              "parameter_mmin": 0,
              "parameter_shortname": "MIX",
              "parameter_type": 0,
              "parameter_unitstyle": 5
            }
          },
          "textcolor": [
            0.145,
            0.149,
            0.157,
            1
          ],
          "varname": "mix"
        }
      },
      {
        "box": {
          "id": "dial_predelay",
          "maxclass": "live.dial",
          "activedialcolor": [
            0.122,
            0.616,
            0.545,
            1
          ],
          "activeneedlecolor": [
            0.145,
            0.149,
            0.157,
            1
          ],
          "dialcolor": [
            0.808,
            0.804,
            0.769,
            1
          ],
          "numinlets": 1,
          "numoutlets": 2,
          "outlettype": [
            "",
            "float"
          ],
          "parameter_enable": 1,
          "patching_rect": [
            85,
            240,
            44,
            48
          ],
          "presentation": 1,
          "presentation_rect": [
            285,
            56,
            42,
            48
          ],
          "saved_attribute_attributes": {
            "valueof": {
              "parameter_initial": [
                10
              ],
              "parameter_initial_enable": 1,
              "parameter_longname": "Pre-Delay",
              "parameter_mmax": 150,
              "parameter_mmin": 0,
              "parameter_shortname": "PRE-DLY",
              "parameter_type": 0,
              "parameter_unitstyle": 2
            }
          },
          "textcolor": [
            0.145,
            0.149,
            0.157,
            1
          ],
          "varname": "predelay"
        }
      },
      {
        "box": {
          "id": "dial_damp",
          "maxclass": "live.dial",
          "activedialcolor": [
            0.949,
            0.329,
            0.106,
            1
          ],
          "activeneedlecolor": [
            0.145,
            0.149,
            0.157,
            1
          ],
          "dialcolor": [
            0.808,
            0.804,
            0.769,
            1
          ],
          "numinlets": 1,
          "numoutlets": 2,
          "outlettype": [
            "",
            "float"
          ],
          "parameter_enable": 1,
          "patching_rect": [
            140,
            240,
            44,
            48
          ],
          "presentation": 1,
          "presentation_rect": [
            328,
            56,
            42,
            48
          ],
          "saved_attribute_attributes": {
            "valueof": {
              "parameter_exponent": 3,
              "parameter_initial": [
                14000
              ],
              "parameter_initial_enable": 1,
              "parameter_longname": "High Damp",
              "parameter_mmax": 20000,
              "parameter_mmin": 400,
              "parameter_shortname": "HI DAMP",
              "parameter_type": 0,
              "parameter_unitstyle": 3
            }
          },
          "textcolor": [
            0.145,
            0.149,
            0.157,
            1
          ],
          "varname": "hi_damp"
        }
      },
      {
        "box": {
          "id": "dial_width",
          "maxclass": "live.dial",
          "activedialcolor": [
            0.122,
            0.616,
            0.545,
            1
          ],
          "activeneedlecolor": [
            0.145,
            0.149,
            0.157,
            1
          ],
          "dialcolor": [
            0.808,
            0.804,
            0.769,
            1
          ],
          "numinlets": 1,
          "numoutlets": 2,
          "outlettype": [
            "",
            "float"
          ],
          "parameter_enable": 1,
          "patching_rect": [
            195,
            240,
            44,
            48
          ],
          "presentation": 1,
          "presentation_rect": [
            371,
            56,
            42,
            48
          ],
          "saved_attribute_attributes": {
            "valueof": {
              "parameter_initial": [
                100
              ],
              "parameter_initial_enable": 1,
              "parameter_longname": "Stereo Width",
              "parameter_mmax": 200,
              "parameter_mmin": 0,
              "parameter_shortname": "WIDTH",
              "parameter_type": 0,
              "parameter_unitstyle": 5
            }
          },
          "textcolor": [
            0.145,
            0.149,
            0.157,
            1
          ],
          "varname": "stereo_width"
        }
      },
      {
        "box": {
          "id": "dial_gain",
          "maxclass": "live.dial",
          "activedialcolor": [
            0.145,
            0.149,
            0.157,
            1
          ],
          "activeneedlecolor": [
            0.145,
            0.149,
            0.157,
            1
          ],
          "dialcolor": [
            0.808,
            0.804,
            0.769,
            1
          ],
          "numinlets": 1,
          "numoutlets": 2,
          "outlettype": [
            "",
            "float"
          ],
          "parameter_enable": 1,
          "patching_rect": [
            250,
            240,
            44,
            48
          ],
          "presentation": 1,
          "presentation_rect": [
            414,
            56,
            42,
            48
          ],
          "saved_attribute_attributes": {
            "valueof": {
              "parameter_initial": [
                0
              ],
              "parameter_initial_enable": 1,
              "parameter_longname": "Wet Gain",
              "parameter_mmax": 12,
              "parameter_mmin": -24,
              "parameter_shortname": "WET dB",
              "parameter_type": 0,
              "parameter_unitstyle": 4
            }
          },
          "textcolor": [
            0.145,
            0.149,
            0.157,
            1
          ],
          "varname": "wet_gain"
        }
      },
      {
        "box": {
          "id": "n4m_server",
          "maxclass": "newobj",
          "numinlets": 1,
          "numoutlets": 2,
          "outlettype": [
            "",
            ""
          ],
          "patching_rect": [
            420,
            250,
            180,
            22
          ],
          "saved_object_attributes": {
            "autostart": 1,
            "defer": 0,
            "watch": 0
          },
          "text": "node.script server.js @autostart 1"
        }
      },
      {
        "box": {
          "id": "msg_start",
          "maxclass": "message",
          "numinlets": 2,
          "numoutlets": 1,
          "outlettype": [
            ""
          ],
          "patching_rect": [
            420,
            215,
            70,
            22
          ],
          "text": "script start"
        }
      },
      {
        "box": {
          "id": "msg_open_folder",
          "maxclass": "message",
          "numinlets": 2,
          "numoutlets": 1,
          "outlettype": [
            ""
          ],
          "patching_rect": [
            500,
            215,
            80,
            22
          ],
          "text": "open_folder"
        }
      },
      {
        "box": {
          "id": "route_n4m",
          "maxclass": "newobj",
          "numinlets": 4,
          "numoutlets": 4,
          "outlettype": [
            "",
            "",
            "",
            ""
          ],
          "patching_rect": [
            420,
            285,
            220,
            22
          ],
          "text": "route status load_ir library_count"
        }
      },
      {
        "box": {
          "id": "unpack_status",
          "maxclass": "newobj",
          "numinlets": 1,
          "numoutlets": 4,
          "outlettype": [
            "",
            "int",
            "",
            ""
          ],
          "patching_rect": [
            420,
            320,
            115,
            22
          ],
          "text": "unpack s 0 s s"
        }
      },
      {
        "box": {
          "id": "sprintf_status",
          "maxclass": "newobj",
          "numinlets": 2,
          "numoutlets": 1,
          "outlettype": [
            ""
          ],
          "patching_rect": [
            420,
            355,
            195,
            22
          ],
          "text": "sprintf set ● LIVE · %s:%ld"
        }
      },
      {
        "box": {
          "id": "unpack_ir",
          "maxclass": "newobj",
          "numinlets": 1,
          "numoutlets": 4,
          "outlettype": [
            "",
            "int",
            "",
            "float"
          ],
          "patching_rect": [
            635,
            320,
            130,
            22
          ],
          "text": "unpack s 2 s 0."
        }
      },
      {
        "box": {
          "id": "sprintf_space_lbl",
          "maxclass": "newobj",
          "numinlets": 2,
          "numoutlets": 1,
          "outlettype": [
            ""
          ],
          "patching_rect": [
            730,
            355,
            165,
            22
          ],
          "text": "sprintf set %s · %.2fs"
        }
      },
      {
        "box": {
          "id": "prep_replace",
          "maxclass": "newobj",
          "numinlets": 1,
          "numoutlets": 1,
          "outlettype": [
            ""
          ],
          "patching_rect": [
            635,
            355,
            90,
            22
          ],
          "text": "prepend replace"
        }
      },
      {
        "box": {
          "id": "ir_buffer",
          "maxclass": "newobj",
          "numinlets": 1,
          "numoutlets": 2,
          "outlettype": [
            "float",
            "bang"
          ],
          "patching_rect": [
            635,
            395,
            140,
            22
          ],
          "text": "buffer~ #0_sp_ir 10000 2"
        }
      },
      {
        "box": {
          "id": "sel_ch",
          "maxclass": "newobj",
          "numinlets": 2,
          "numoutlets": 2,
          "outlettype": [
            "bang",
            "bang"
          ],
          "patching_rect": [
            790,
            425,
            45,
            22
          ],
          "text": "sel 1"
        }
      },
      {
        "box": {
          "id": "int_ch",
          "maxclass": "newobj",
          "numinlets": 2,
          "numoutlets": 1,
          "outlettype": [
            "int"
          ],
          "patching_rect": [
            790,
            395,
            35,
            22
          ],
          "text": "i 2"
        }
      },
      {
        "box": {
          "id": "msg_set_mono",
          "maxclass": "message",
          "numinlets": 2,
          "numoutlets": 1,
          "outlettype": [
            ""
          ],
          "patching_rect": [
            680,
            460,
            230,
            22
          ],
          "text": "clear, set 1 1 #0_sp_ir 1, set 2 2 #0_sp_ir 1"
        }
      },
      {
        "box": {
          "id": "msg_set_stereo",
          "maxclass": "message",
          "numinlets": 2,
          "numoutlets": 1,
          "outlettype": [
            ""
          ],
          "patching_rect": [
            680,
            490,
            230,
            22
          ],
          "text": "clear, set 1 1 #0_sp_ir 1, set 2 2 #0_sp_ir 2"
        }
      },
      {
        "box": {
          "id": "audio_in",
          "maxclass": "newobj",
          "numinlets": 2,
          "numoutlets": 2,
          "outlettype": [
            "signal",
            "signal"
          ],
          "patching_rect": [
            30,
            340,
            60,
            22
          ],
          "text": "plugin~"
        }
      },
      {
        "box": {
          "id": "tapin_l",
          "maxclass": "newobj",
          "numinlets": 1,
          "numoutlets": 1,
          "outlettype": [
            "tapconnect"
          ],
          "patching_rect": [
            110,
            385,
            72,
            22
          ],
          "text": "tapin~ 200"
        }
      },
      {
        "box": {
          "id": "tapin_r",
          "maxclass": "newobj",
          "numinlets": 1,
          "numoutlets": 1,
          "outlettype": [
            "tapconnect"
          ],
          "patching_rect": [
            195,
            385,
            72,
            22
          ],
          "text": "tapin~ 200"
        }
      },
      {
        "box": {
          "id": "tapout_l",
          "maxclass": "newobj",
          "numinlets": 1,
          "numoutlets": 1,
          "outlettype": [
            "signal"
          ],
          "patching_rect": [
            110,
            420,
            72,
            22
          ],
          "text": "tapout~ 10"
        }
      },
      {
        "box": {
          "id": "tapout_r",
          "maxclass": "newobj",
          "numinlets": 1,
          "numoutlets": 1,
          "outlettype": [
            "signal"
          ],
          "patching_rect": [
            195,
            420,
            72,
            22
          ],
          "text": "tapout~ 10"
        }
      },
      {
        "box": {
          "id": "convolver",
          "maxclass": "newobj",
          "numinlets": 2,
          "numoutlets": 2,
          "outlettype": [
            "signal",
            "signal"
          ],
          "patching_rect": [
            110,
            465,
            145,
            22
          ],
          "text": "multiconvolve~ 2 2 zero"
        }
      },
      {
        "box": {
          "id": "damp_l",
          "maxclass": "newobj",
          "numinlets": 2,
          "numoutlets": 1,
          "outlettype": [
            "signal"
          ],
          "patching_rect": [
            110,
            505,
            95,
            22
          ],
          "text": "onepole~ 14000."
        }
      },
      {
        "box": {
          "id": "damp_r",
          "maxclass": "newobj",
          "numinlets": 2,
          "numoutlets": 1,
          "outlettype": [
            "signal"
          ],
          "patching_rect": [
            215,
            505,
            95,
            22
          ],
          "text": "onepole~ 14000."
        }
      },
      {
        "box": {
          "id": "ms_mid",
          "maxclass": "newobj",
          "numinlets": 2,
          "numoutlets": 1,
          "outlettype": [
            "signal"
          ],
          "patching_rect": [
            110,
            550,
            35,
            22
          ],
          "text": "+~"
        }
      },
      {
        "box": {
          "id": "ms_mid_half",
          "maxclass": "newobj",
          "numinlets": 2,
          "numoutlets": 1,
          "outlettype": [
            "signal"
          ],
          "patching_rect": [
            110,
            580,
            45,
            22
          ],
          "text": "*~ 0.5"
        }
      },
      {
        "box": {
          "id": "ms_side",
          "maxclass": "newobj",
          "numinlets": 2,
          "numoutlets": 1,
          "outlettype": [
            "signal"
          ],
          "patching_rect": [
            185,
            550,
            35,
            22
          ],
          "text": "-~"
        }
      },
      {
        "box": {
          "id": "ms_side_half",
          "maxclass": "newobj",
          "numinlets": 2,
          "numoutlets": 1,
          "outlettype": [
            "signal"
          ],
          "patching_rect": [
            185,
            580,
            45,
            22
          ],
          "text": "*~ 0.5"
        }
      },
      {
        "box": {
          "id": "width_scale",
          "maxclass": "newobj",
          "numinlets": 2,
          "numoutlets": 1,
          "outlettype": [
            "float"
          ],
          "patching_rect": [
            260,
            545,
            50,
            22
          ],
          "text": "* 0.01"
        }
      },
      {
        "box": {
          "id": "mono_invert",
          "maxclass": "newobj",
          "numinlets": 2,
          "numoutlets": 1,
          "outlettype": [
            "int"
          ],
          "patching_rect": [
            320,
            545,
            45,
            22
          ],
          "text": "== 0"
        }
      },
      {
        "box": {
          "id": "width_gate",
          "maxclass": "newobj",
          "numinlets": 2,
          "numoutlets": 1,
          "outlettype": [
            "float"
          ],
          "patching_rect": [
            260,
            580,
            50,
            22
          ],
          "text": "* 1."
        }
      },
      {
        "box": {
          "id": "ms_side_scaled",
          "maxclass": "newobj",
          "numinlets": 2,
          "numoutlets": 1,
          "outlettype": [
            "signal"
          ],
          "patching_rect": [
            185,
            615,
            50,
            22
          ],
          "text": "*~ 1."
        }
      },
      {
        "box": {
          "id": "wet_l_ms",
          "maxclass": "newobj",
          "numinlets": 2,
          "numoutlets": 1,
          "outlettype": [
            "signal"
          ],
          "patching_rect": [
            110,
            650,
            35,
            22
          ],
          "text": "+~"
        }
      },
      {
        "box": {
          "id": "wet_r_ms",
          "maxclass": "newobj",
          "numinlets": 2,
          "numoutlets": 1,
          "outlettype": [
            "signal"
          ],
          "patching_rect": [
            185,
            650,
            35,
            22
          ],
          "text": "-~"
        }
      },
      {
        "box": {
          "id": "dbtoa_wet",
          "maxclass": "newobj",
          "numinlets": 1,
          "numoutlets": 1,
          "outlettype": [
            ""
          ],
          "patching_rect": [
            275,
            650,
            45,
            22
          ],
          "text": "dbtoa"
        }
      },
      {
        "box": {
          "id": "wet_gain_l",
          "maxclass": "newobj",
          "numinlets": 2,
          "numoutlets": 1,
          "outlettype": [
            "signal"
          ],
          "patching_rect": [
            110,
            685,
            45,
            22
          ],
          "text": "*~ 1."
        }
      },
      {
        "box": {
          "id": "wet_gain_r",
          "maxclass": "newobj",
          "numinlets": 2,
          "numoutlets": 1,
          "outlettype": [
            "signal"
          ],
          "patching_rect": [
            185,
            685,
            45,
            22
          ],
          "text": "*~ 1."
        }
      },
      {
        "box": {
          "id": "mix_norm",
          "maxclass": "newobj",
          "numinlets": 2,
          "numoutlets": 1,
          "outlettype": [
            "float"
          ],
          "patching_rect": [
            330,
            685,
            50,
            22
          ],
          "text": "* 0.01"
        }
      },
      {
        "box": {
          "id": "dry_inv",
          "maxclass": "newobj",
          "numinlets": 2,
          "numoutlets": 1,
          "outlettype": [
            "float"
          ],
          "patching_rect": [
            390,
            685,
            45,
            22
          ],
          "text": "!- 1."
        }
      },
      {
        "box": {
          "id": "dry_mul_l",
          "maxclass": "newobj",
          "numinlets": 2,
          "numoutlets": 1,
          "outlettype": [
            "signal"
          ],
          "patching_rect": [
            20,
            725,
            45,
            22
          ],
          "text": "*~ 0.65"
        }
      },
      {
        "box": {
          "id": "dry_mul_r",
          "maxclass": "newobj",
          "numinlets": 2,
          "numoutlets": 1,
          "outlettype": [
            "signal"
          ],
          "patching_rect": [
            70,
            725,
            45,
            22
          ],
          "text": "*~ 0.65"
        }
      },
      {
        "box": {
          "id": "wet_mul_l",
          "maxclass": "newobj",
          "numinlets": 2,
          "numoutlets": 1,
          "outlettype": [
            "signal"
          ],
          "patching_rect": [
            130,
            725,
            45,
            22
          ],
          "text": "*~ 0.35"
        }
      },
      {
        "box": {
          "id": "wet_mul_r",
          "maxclass": "newobj",
          "numinlets": 2,
          "numoutlets": 1,
          "outlettype": [
            "signal"
          ],
          "patching_rect": [
            185,
            725,
            45,
            22
          ],
          "text": "*~ 0.35"
        }
      },
      {
        "box": {
          "id": "sum_l",
          "maxclass": "newobj",
          "numinlets": 2,
          "numoutlets": 1,
          "outlettype": [
            "signal"
          ],
          "patching_rect": [
            45,
            765,
            35,
            22
          ],
          "text": "+~"
        }
      },
      {
        "box": {
          "id": "sum_r",
          "maxclass": "newobj",
          "numinlets": 2,
          "numoutlets": 1,
          "outlettype": [
            "signal"
          ],
          "patching_rect": [
            130,
            765,
            35,
            22
          ],
          "text": "+~"
        }
      },
      {
        "box": {
          "id": "audio_out",
          "maxclass": "newobj",
          "numinlets": 2,
          "numoutlets": 0,
          "patching_rect": [
            45,
            805,
            65,
            22
          ],
          "text": "plugout~"
        }
      }
    ],
    "lines": [
      {
        "patchline": {
          "source": [
            "btn_restart",
            0
          ],
          "destination": [
            "msg_start",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "msg_start",
            0
          ],
          "destination": [
            "n4m_server",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "btn_open_folder",
            0
          ],
          "destination": [
            "msg_open_folder",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "msg_open_folder",
            0
          ],
          "destination": [
            "n4m_server",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "n4m_server",
            0
          ],
          "destination": [
            "route_n4m",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "route_n4m",
            0
          ],
          "destination": [
            "unpack_status",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "unpack_status",
            2
          ],
          "destination": [
            "sprintf_status",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "unpack_status",
            1
          ],
          "destination": [
            "sprintf_status",
            1
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "sprintf_status",
            0
          ],
          "destination": [
            "lbl_status",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "route_n4m",
            1
          ],
          "destination": [
            "unpack_ir",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "unpack_ir",
            0
          ],
          "destination": [
            "prep_replace",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "prep_replace",
            0
          ],
          "destination": [
            "ir_buffer",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "unpack_ir",
            1
          ],
          "destination": [
            "int_ch",
            1
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "ir_buffer",
            1
          ],
          "destination": [
            "int_ch",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "int_ch",
            0
          ],
          "destination": [
            "sel_ch",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "sel_ch",
            0
          ],
          "destination": [
            "msg_set_mono",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "sel_ch",
            1
          ],
          "destination": [
            "msg_set_stereo",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "msg_set_mono",
            0
          ],
          "destination": [
            "convolver",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "msg_set_stereo",
            0
          ],
          "destination": [
            "convolver",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "unpack_ir",
            2
          ],
          "destination": [
            "sprintf_space_lbl",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "unpack_ir",
            3
          ],
          "destination": [
            "sprintf_space_lbl",
            1
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "sprintf_space_lbl",
            0
          ],
          "destination": [
            "lbl_space_name",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "audio_in",
            0
          ],
          "destination": [
            "dry_mul_l",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "audio_in",
            1
          ],
          "destination": [
            "dry_mul_r",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "audio_in",
            0
          ],
          "destination": [
            "tapin_l",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "audio_in",
            1
          ],
          "destination": [
            "tapin_r",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "tapin_l",
            0
          ],
          "destination": [
            "tapout_l",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "tapin_r",
            0
          ],
          "destination": [
            "tapout_r",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "dial_predelay",
            0
          ],
          "destination": [
            "tapout_l",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "dial_predelay",
            0
          ],
          "destination": [
            "tapout_r",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "tapout_l",
            0
          ],
          "destination": [
            "convolver",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "tapout_r",
            0
          ],
          "destination": [
            "convolver",
            1
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "convolver",
            0
          ],
          "destination": [
            "damp_l",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "convolver",
            1
          ],
          "destination": [
            "damp_r",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "dial_damp",
            0
          ],
          "destination": [
            "damp_l",
            1
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "dial_damp",
            0
          ],
          "destination": [
            "damp_r",
            1
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "damp_l",
            0
          ],
          "destination": [
            "ms_mid",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "damp_r",
            0
          ],
          "destination": [
            "ms_mid",
            1
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "ms_mid",
            0
          ],
          "destination": [
            "ms_mid_half",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "damp_l",
            0
          ],
          "destination": [
            "ms_side",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "damp_r",
            0
          ],
          "destination": [
            "ms_side",
            1
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "ms_side",
            0
          ],
          "destination": [
            "ms_side_half",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "dial_width",
            0
          ],
          "destination": [
            "width_scale",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "width_scale",
            0
          ],
          "destination": [
            "width_gate",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "btn_mono",
            0
          ],
          "destination": [
            "mono_invert",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "mono_invert",
            0
          ],
          "destination": [
            "width_gate",
            1
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "width_gate",
            0
          ],
          "destination": [
            "ms_side_scaled",
            1
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "ms_side_half",
            0
          ],
          "destination": [
            "ms_side_scaled",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "ms_mid_half",
            0
          ],
          "destination": [
            "wet_l_ms",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "ms_side_scaled",
            0
          ],
          "destination": [
            "wet_l_ms",
            1
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "ms_mid_half",
            0
          ],
          "destination": [
            "wet_r_ms",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "ms_side_scaled",
            0
          ],
          "destination": [
            "wet_r_ms",
            1
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "dial_gain",
            0
          ],
          "destination": [
            "dbtoa_wet",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "wet_l_ms",
            0
          ],
          "destination": [
            "wet_gain_l",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "wet_r_ms",
            0
          ],
          "destination": [
            "wet_gain_r",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "dbtoa_wet",
            0
          ],
          "destination": [
            "wet_gain_l",
            1
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "dbtoa_wet",
            0
          ],
          "destination": [
            "wet_gain_r",
            1
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "dial_mix",
            0
          ],
          "destination": [
            "mix_norm",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "mix_norm",
            0
          ],
          "destination": [
            "dry_inv",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "mix_norm",
            0
          ],
          "destination": [
            "wet_mul_l",
            1
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "mix_norm",
            0
          ],
          "destination": [
            "wet_mul_r",
            1
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "dry_inv",
            0
          ],
          "destination": [
            "dry_mul_l",
            1
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "dry_inv",
            0
          ],
          "destination": [
            "dry_mul_r",
            1
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "wet_gain_l",
            0
          ],
          "destination": [
            "wet_mul_l",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "wet_gain_r",
            0
          ],
          "destination": [
            "wet_mul_r",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "dry_mul_l",
            0
          ],
          "destination": [
            "sum_l",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "wet_mul_l",
            0
          ],
          "destination": [
            "sum_l",
            1
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "dry_mul_r",
            0
          ],
          "destination": [
            "sum_r",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "wet_mul_r",
            0
          ],
          "destination": [
            "sum_r",
            1
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "sum_l",
            0
          ],
          "destination": [
            "audio_out",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "sum_r",
            0
          ],
          "destination": [
            "audio_out",
            1
          ]
        }
      }
    ],
    "parameters": {
      "obj-dial_mix": [
        "Dry/Wet",
        "MIX",
        0
      ],
      "obj-dial_predelay": [
        "Pre-Delay",
        "PRE-DLY",
        0
      ],
      "obj-dial_damp": [
        "High Damp",
        "HI DAMP",
        0
      ],
      "obj-dial_width": [
        "Stereo Width",
        "WIDTH",
        0
      ],
      "obj-dial_gain": [
        "Wet Gain",
        "WET dB",
        0
      ],
      "obj-btn_mono": [
        "Mono Check",
        "MONO CHK",
        0
      ]
    },
    "dependency_cache": [
      {
        "name": "server.js",
        "bootpath": ".",
        "type": "TEXT",
        "implicit": 1
      }
    ],
    "autosave": 0
  }
}
