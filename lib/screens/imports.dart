import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/chat_conversation.dart';
import '../models/id_generator.dart';
import '../models/chat_message.dart';
import '../models/study_mode.dart';
import '../services/ai_service.dart';
import '../widgets/message_bubble.dart';
