import 'package:flutter/material.dart';

class StatusItem {
  const StatusItem({
    required this.id,
    required this.timeLabel,
    this.text,
    this.caption,
    this.imageAsset,
    this.backgroundColors,
    this.likes = 0,
    this.isViewed = false,
  });

  final String id;
  final String timeLabel;
  final String? text;
  final String? caption;
  final String? imageAsset;
  final List<Color>? backgroundColors;
  final int likes;
  final bool isViewed;

  StatusItem copyWith({int? likes, bool? isViewed}) {
    return StatusItem(
      id: id,
      timeLabel: timeLabel,
      text: text,
      caption: caption,
      imageAsset: imageAsset,
      backgroundColors: backgroundColors,
      likes: likes ?? this.likes,
      isViewed: isViewed ?? this.isViewed,
    );
  }
}

class ContactStatusGroup {
  const ContactStatusGroup({
    required this.contactId,
    required this.name,
    required this.avatarPath,
    required this.items,
    this.isMine = false,
  });

  final String contactId;
  final String name;
  final String avatarPath;
  final List<StatusItem> items;
  final bool isMine;

  bool get hasUnviewed => items.any((i) => !i.isViewed);
  String get latestTime => items.isEmpty ? '' : items.last.timeLabel;

  ContactStatusGroup copyWith({List<StatusItem>? items}) {
    return ContactStatusGroup(
      contactId: contactId,
      name: name,
      avatarPath: avatarPath,
      items: items ?? this.items,
      isMine: isMine,
    );
  }
}
