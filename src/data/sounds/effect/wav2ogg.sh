#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2015 - 2026 Ricky K. Thomson and the Boxclip development team
for i in *.wav; do ffmpeg -i $i ${i%.wav}.ogg && rm $i; done

