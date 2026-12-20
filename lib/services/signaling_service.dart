import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../config/app_config.dart';
import 'push_service.dart';

class SignalingService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  RTCPeerConnection? peerConnection;
  MediaStream? localStream;
  MediaStream? remoteStream;

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _callDocSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _remoteIceSub;

  Function(MediaStream stream)? onAddRemoteStream;
  Function()? onCallEnded;

  Future<MediaStream> openUserMedia({required bool isVideo}) async {
    final Map<String, dynamic> mediaConstraints = {
      'audio': true,
      'video': isVideo
          ? {
              'facingMode': 'user',
              'width': {'ideal': 1280},
              'height': {'ideal': 720},
            }
          : false,
    };

    localStream = await navigator.mediaDevices.getUserMedia(mediaConstraints);
    return localStream!;
  }

  Future<String> createCall({
    required String callerId,
    required String callerUsername,
    required String calleeId,
    required String calleeUsername,
    required bool isVideo,
  }) async {
    final callRef = _db.collection('calls').doc();
    final callerCandidates = callRef.collection('callerCandidates');

    peerConnection = await createPeerConnection(AppConfig.iceServersConfig);

    localStream?.getTracks().forEach((track) {
      peerConnection?.addTrack(track, localStream!);
    });

    peerConnection?.onIceCandidate = (RTCIceCandidate candidate) {
      if (candidate.candidate != null) {
        callerCandidates.add(candidate.toMap());
      }
    };

    peerConnection?.onTrack = (RTCTrackEvent event) {
      if (event.streams.isNotEmpty) {
        remoteStream = event.streams[0];
        onAddRemoteStream?.call(remoteStream!);
      }
    };

    peerConnection?.onConnectionState = (RTCPeerConnectionState state) {
      if (state == RTCPeerConnectionState.RTCPeerConnectionStateDisconnected ||
          state == RTCPeerConnectionState.RTCPeerConnectionStateFailed ||
          state == RTCPeerConnectionState.RTCPeerConnectionStateClosed) {
        onCallEnded?.call();
      }
    };

    final offer = await peerConnection!.createOffer();
    await peerConnection!.setLocalDescription(offer);

    await callRef.set({
      'callerId': callerId,
      'callerUsername': callerUsername,
      'calleeId': calleeId,
      'calleeUsername': calleeUsername,
      'isVideo': isVideo,
      'status': 'ringing',
      'offer': {'type': offer.type, 'sdp': offer.sdp},
      'createdAt': FieldValue.serverTimestamp(),
      'createdAtMs': DateTime.now().millisecondsSinceEpoch,
    });

    // FCM push: callee's phone rings even if app is closed / phone rebooted
    unawaited(PushService.sendCallPush(callRef.id));

    // Listen for callee answer
    _callDocSub = callRef.snapshots().listen((snapshot) async {
      final data = snapshot.data();
      if (data == null) return;

      if (data['answer'] != null &&
          (await peerConnection?.getRemoteDescription()) == null) {
        final answerMap = Map<String, dynamic>.from(data['answer']);
        await peerConnection?.setRemoteDescription(
          RTCSessionDescription(answerMap['sdp'], answerMap['type']),
        );
      }

      final status = data['status'] as String?;
      if (status == 'rejected' || status == 'ended' || status == 'missed') {
        onCallEnded?.call();
      }
    });

    // Listen for callee ICE candidates
    _remoteIceSub =
        callRef.collection('calleeCandidates').snapshots().listen((snap) {
      for (final change in snap.docChanges) {
        if (change.type == DocumentChangeType.added) {
          final data = change.doc.data();
          if (data != null) {
            peerConnection?.addCandidate(
              RTCIceCandidate(
                data['candidate'],
                data['sdpMid'],
                data['sdpMLineIndex'],
              ),
            );
          }
        }
      }
    });

    return callRef.id;
  }

  Future<void> acceptCall({required String callId}) async {
    final callRef = _db.collection('calls').doc(callId);
    final callSnap = await callRef.get();
    final data = callSnap.data();
    if (data == null) return;

    final calleeCandidates = callRef.collection('calleeCandidates');
    peerConnection = await createPeerConnection(AppConfig.iceServersConfig);

    localStream?.getTracks().forEach((track) {
      peerConnection?.addTrack(track, localStream!);
    });

    peerConnection?.onIceCandidate = (RTCIceCandidate candidate) {
      if (candidate.candidate != null) {
        calleeCandidates.add(candidate.toMap());
      }
    };

    peerConnection?.onTrack = (RTCTrackEvent event) {
      if (event.streams.isNotEmpty) {
        remoteStream = event.streams[0];
        onAddRemoteStream?.call(remoteStream!);
      }
    };

    peerConnection?.onConnectionState = (RTCPeerConnectionState state) {
      if (state == RTCPeerConnectionState.RTCPeerConnectionStateDisconnected ||
          state == RTCPeerConnectionState.RTCPeerConnectionStateFailed ||
          state == RTCPeerConnectionState.RTCPeerConnectionStateClosed) {
        onCallEnded?.call();
      }
    };

    final offerMap = Map<String, dynamic>.from(data['offer']);
    await peerConnection!.setRemoteDescription(
      RTCSessionDescription(offerMap['sdp'], offerMap['type']),
    );

    final answer = await peerConnection!.createAnswer();
    await peerConnection!.setLocalDescription(answer);

    await callRef.update({
      'status': 'accepted',
      'answer': {'type': answer.type, 'sdp': answer.sdp},
    });

    // Listen for remote status changes
    _callDocSub = callRef.snapshots().listen((snapshot) {
      final snapData = snapshot.data();
      if (snapData == null) return;
      final status = snapData['status'] as String?;
      if (status == 'ended' || status == 'rejected' || status == 'missed') {
        onCallEnded?.call();
      }
    });

    // Listen for caller ICE candidates
    _remoteIceSub =
        callRef.collection('callerCandidates').snapshots().listen((snap) {
      for (final change in snap.docChanges) {
        if (change.type == DocumentChangeType.added) {
          final cData = change.doc.data();
          if (cData != null) {
            peerConnection?.addCandidate(
              RTCIceCandidate(
                cData['candidate'],
                cData['sdpMid'],
                cData['sdpMLineIndex'],
              ),
            );
          }
        }
      }
    });
  }

  static Future<void> rejectCall(String callId) async {
    try {
      await FirebaseFirestore.instance
          .collection('calls')
          .doc(callId)
          .update({'status': 'rejected'});
    } catch (e) {
      debugPrint('rejectCall error: $e');
    }
  }

  static Future<void> endCall(String callId) async {
    try {
      await FirebaseFirestore.instance
          .collection('calls')
          .doc(callId)
          .update({'status': 'ended'});
      unawaited(PushService.sendCallCancel(callId));
    } catch (e) {
      debugPrint('endCall error: $e');
    }
  }

  static Future<void> markMissed(String callId) async {
    try {
      await FirebaseFirestore.instance
          .collection('calls')
          .doc(callId)
          .update({'status': 'missed'});
      unawaited(PushService.sendCallCancel(callId));
    } catch (e) {
      debugPrint('markMissed error: $e');
    }
  }

  static Stream<DocumentSnapshot<Map<String, dynamic>>> watchCallStatus(
      String callId) {
    return FirebaseFirestore.instance
        .collection('calls')
        .doc(callId)
        .snapshots();
  }

  /// Listens for fresh incoming calls (ignores stale docs > 45s old).
  static Stream<QuerySnapshot<Map<String, dynamic>>> listenForIncomingCalls(
      String myId) {
    return FirebaseFirestore.instance
        .collection('calls')
        .where('calleeId', isEqualTo: myId)
        .where('status', isEqualTo: 'ringing')
        .snapshots();
  }

  static bool isFreshCall(Map<String, dynamic> data) {
    final createdAtMs = data['createdAtMs'] as int?;
    if (createdAtMs == null) return true;
    final ageMs = DateTime.now().millisecondsSinceEpoch - createdAtMs;
    return ageMs <= AppConfig.staleCallMaxAgeSeconds * 1000;
  }

  static Future<void> logRecentCall({
    required String myId,
    required String otherId,
    required String otherUsername,
    required bool isVideo,
    required String direction, // 'outgoing' or 'incoming'
    required bool isMissed,
  }) async {
    if (myId.isEmpty || otherId.isEmpty) return;
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(myId)
          .collection('recentCalls')
          .add({
        'otherId': otherId,
        'otherUsername': otherUsername,
        'isVideo': isVideo,
        'direction': direction,
        'isMissed': isMissed,
        'timestamp': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('logRecentCall error: $e');
    }
  }

  Future<void> switchCamera() async {
    if (localStream == null) return;
    final videoTracks = localStream!.getVideoTracks();
    if (videoTracks.isNotEmpty) {
      await Helper.switchCamera(videoTracks.first);
    }
  }

  void toggleMic(bool muted) {
    localStream?.getAudioTracks().forEach((track) {
      track.enabled = !muted;
    });
  }

  void toggleCamera(bool cameraOff) {
    localStream?.getVideoTracks().forEach((track) {
      track.enabled = !cameraOff;
    });
  }

  Future<void> toggleSpeaker(bool speakerOn) async {
    await Helper.setSpeakerphoneOn(speakerOn);
  }

  Future<void> dispose() async {
    await _callDocSub?.cancel();
    await _remoteIceSub?.cancel();
    _callDocSub = null;
    _remoteIceSub = null;

    localStream?.getTracks().forEach((t) => t.stop());
    await localStream?.dispose();
    remoteStream?.getTracks().forEach((t) => t.stop());
    await remoteStream?.dispose();
    await peerConnection?.close();

    localStream = null;
    remoteStream = null;
    peerConnection = null;
  }
}
