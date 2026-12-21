#import "NotchMediaRemoteAdapter.h"

#import <AppKit/AppKit.h>
#import <Foundation/Foundation.h>
#import <math.h>
#import <stdio.h>
#import <stdlib.h>
#import <string.h>
#import <unistd.h>

typedef void (^NowPlayingInfoCallback)(CFDictionaryRef info);
typedef void (^NowPlayingApplicationPIDCallback)(int pid);
typedef void (^NowPlayingApplicationIsPlayingCallback)(BOOL isPlaying);
typedef void (^NowPlayingClientCallback)(id client);
typedef void (*MRGetNowPlayingInfoFunction)(dispatch_queue_t queue, NowPlayingInfoCallback callback);
typedef void (*MRGetNowPlayingApplicationPIDFunction)(dispatch_queue_t queue, NowPlayingApplicationPIDCallback callback);
typedef void (*MRGetNowPlayingApplicationIsPlayingFunction)(dispatch_queue_t queue, NowPlayingApplicationIsPlayingCallback callback);
typedef void (*MRGetNowPlayingClientFunction)(dispatch_queue_t queue, NowPlayingClientCallback callback);
typedef void (*MRRegisterForNowPlayingNotificationsFunction)(dispatch_queue_t queue);
typedef void (*MRUnregisterForNowPlayingNotificationsFunction)(void);
typedef void (*MRSendCommandFunction)(int command, CFDictionaryRef options);
// The calls below name one app ("client") instead of whichever holds Now Playing.
typedef id (*MRGetLocalOriginFunction)(void);
typedef void (*MRGetNowPlayingClientsFunction)(dispatch_queue_t queue, void (^callback)(NSArray *clients));
typedef void (*MRGetNowPlayingInfoForClientFunction)(
    id client, id origin, BOOL includesArtwork, dispatch_queue_t queue, NowPlayingInfoCallback callback);
typedef void (*MRGetPlaybackStateForClientFunction)(
    id client, id origin, dispatch_queue_t queue, void (^callback)(uint32_t state));

static MRGetNowPlayingInfoFunction getNowPlayingInfoFunction = NULL;
static MRGetNowPlayingApplicationPIDFunction getNowPlayingApplicationPIDFunction = NULL;
static MRGetNowPlayingApplicationIsPlayingFunction getNowPlayingApplicationIsPlayingFunction = NULL;
static MRGetNowPlayingClientFunction getNowPlayingClientFunction = NULL;
static MRRegisterForNowPlayingNotificationsFunction registerForNowPlayingNotificationsFunction = NULL;
static MRUnregisterForNowPlayingNotificationsFunction unregisterForNowPlayingNotificationsFunction = NULL;
static MRSendCommandFunction sendCommandFunction = NULL;
static MRGetLocalOriginFunction getLocalOriginFunction = NULL;
static MRGetNowPlayingClientsFunction getNowPlayingClientsFunction = NULL;
static MRGetNowPlayingInfoForClientFunction getNowPlayingInfoForClientFunction = NULL;
static MRGetPlaybackStateForClientFunction getPlaybackStateForClientFunction = NULL;
static CFBundleRef mediaRemoteBundle = NULL;
static BOOL didLoadMediaRemote = NO;

static void LoadMediaRemote(void) {
    if (didLoadMediaRemote) {
        return;
    }

    didLoadMediaRemote = YES;
    NSURL *frameworkURL = [NSURL fileURLWithPath:@"/System/Library/PrivateFrameworks/MediaRemote.framework"];
    CFBundleRef bundle = CFBundleCreate(kCFAllocatorDefault, (__bridge CFURLRef)frameworkURL);
    if (bundle == NULL || !CFBundleLoadExecutable(bundle)) {
        if (bundle != NULL) {
            CFRelease(bundle);
        }
        return;
    }
    mediaRemoteBundle = bundle;

    getNowPlayingInfoFunction = (MRGetNowPlayingInfoFunction)CFBundleGetFunctionPointerForName(
        bundle,
        CFSTR("MRMediaRemoteGetNowPlayingInfo")
    );
    getNowPlayingApplicationPIDFunction = (MRGetNowPlayingApplicationPIDFunction)CFBundleGetFunctionPointerForName(
        bundle,
        CFSTR("MRMediaRemoteGetNowPlayingApplicationPID")
    );
    getNowPlayingApplicationIsPlayingFunction = (MRGetNowPlayingApplicationIsPlayingFunction)
        CFBundleGetFunctionPointerForName(
            bundle,
            CFSTR("MRMediaRemoteGetNowPlayingApplicationIsPlaying")
        );
    getNowPlayingClientFunction = (MRGetNowPlayingClientFunction)CFBundleGetFunctionPointerForName(
        bundle,
        CFSTR("MRMediaRemoteGetNowPlayingClient")
    );
    registerForNowPlayingNotificationsFunction = (MRRegisterForNowPlayingNotificationsFunction)
        CFBundleGetFunctionPointerForName(
            bundle,
            CFSTR("MRMediaRemoteRegisterForNowPlayingNotifications")
        );
    unregisterForNowPlayingNotificationsFunction = (MRUnregisterForNowPlayingNotificationsFunction)
        CFBundleGetFunctionPointerForName(
            bundle,
            CFSTR("MRMediaRemoteUnregisterForNowPlayingNotifications")
        );
    sendCommandFunction = (MRSendCommandFunction)CFBundleGetFunctionPointerForName(
        bundle,
        CFSTR("MRMediaRemoteSendCommand")
    );
    getLocalOriginFunction = (MRGetLocalOriginFunction)CFBundleGetFunctionPointerForName(
        bundle,
        CFSTR("MRMediaRemoteGetLocalOrigin")
    );
    getNowPlayingClientsFunction = (MRGetNowPlayingClientsFunction)CFBundleGetFunctionPointerForName(
        bundle,
        CFSTR("MRMediaRemoteGetNowPlayingClients")
    );
    getNowPlayingInfoForClientFunction = (MRGetNowPlayingInfoForClientFunction)CFBundleGetFunctionPointerForName(
        bundle,
        CFSTR("MRMediaRemoteGetNowPlayingInfoForClient")
    );
    getPlaybackStateForClientFunction = (MRGetPlaybackStateForClientFunction)CFBundleGetFunctionPointerForName(
        bundle,
        CFSTR("MRMediaRemoteGetPlaybackStateForClient")
    );
}

static BOOL CanReadClients(void) {
    return getLocalOriginFunction != NULL && getNowPlayingClientsFunction != NULL
        && getNowPlayingInfoForClientFunction != NULL && getPlaybackStateForClientFunction != NULL;
}

static NSString *StringValue(NSDictionary *dictionary, NSString *key) {
    id value = dictionary[key];
    if ([value isKindOfClass:NSString.class]) {
        return [value stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    }
    return nil;
}

static double DoubleValue(NSDictionary *dictionary, NSString *key) {
    id value = dictionary[key];
    if ([value respondsToSelector:@selector(doubleValue)]) {
        return [value doubleValue];
    }
    return 0;
}

static double SafeJSONDouble(double value) {
    return isfinite(value) ? value : 0;
}

static NSNumber *JSONNumber(double value) {
    return @(SafeJSONDouble(value));
}

static NSDate *DateValue(NSDictionary *dictionary, NSString *key) {
    id value = dictionary[key];
    return [value isKindOfClass:NSDate.class] ? value : nil;
}

static NSData *DataValue(NSDictionary *dictionary, NSString *key) {
    id value = dictionary[key];
    return [value isKindOfClass:NSData.class] ? value : nil;
}

static NSString *FirstStringValue(NSDictionary *dictionary, NSArray<NSString *> *keys) {
    for (NSString *key in keys) {
        NSString *value = StringValue(dictionary, key);
        if (value.length > 0) {
            return value;
        }
    }
    return nil;
}

static NSString *JSONString(NSDictionary *payload) {
    @try {
        if (![NSJSONSerialization isValidJSONObject:payload]) {
            return @"{\"available\":false}";
        }

        NSData *data = [NSJSONSerialization dataWithJSONObject:payload options:0 error:nil];
        if (data == nil) {
            return @"{\"available\":false}";
        }
        return [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] ?: @"{\"available\":false}";
    } @catch (NSException *exception) {
        return @"{\"available\":false}";
    }
}

static NSRunningApplication *ApplicationForProcessIdentifier(int pid) {
    if (pid <= 0) {
        return nil;
    }
    return [NSRunningApplication runningApplicationWithProcessIdentifier:pid];
}

static NSString *ClientStringValue(id client, SEL selector) {
    if (client == nil || ![client respondsToSelector:selector]) {
        return nil;
    }

#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
    id value = [client performSelector:selector];
#pragma clang diagnostic pop

    if (![value isKindOfClass:NSString.class]) {
        return nil;
    }
    return [value stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
}

static NSDictionary *MetadataPayload(NSDictionary *result) {
    if (result == nil) {
        return @{};
    }

    NSString *title = StringValue(result, @"kMRMediaRemoteNowPlayingInfoTitle");
    double playbackRate = SafeJSONDouble(DoubleValue(result, @"kMRMediaRemoteNowPlayingInfoPlaybackRate"));
    double position = DoubleValue(result, @"kMRMediaRemoteNowPlayingInfoElapsedTime");
    NSDate *timestamp = DateValue(result, @"kMRMediaRemoteNowPlayingInfoTimestamp");
    if (playbackRate > 0 && timestamp != nil) {
        position += NSDate.date.timeIntervalSince1970 - timestamp.timeIntervalSince1970;
    }
    position = SafeJSONDouble(position);

    NSString *sourceBundleIdentifier = FirstStringValue(result, @[
        @"kMRMediaRemoteNowPlayingInfoClientBundleIdentifier",
        @"kMRMediaRemoteNowPlayingInfoBundleIdentifier",
        @"bundleIdentifier",
        @"sourceBundleIdentifier"
    ]);
    NSString *parentApplicationBundleIdentifier = FirstStringValue(result, @[
        @"kMRMediaRemoteNowPlayingInfoParentApplicationBundleIdentifier",
        @"parentApplicationBundleIdentifier"
    ]);
    NSString *sourceName = FirstStringValue(result, @[
        @"kMRMediaRemoteNowPlayingInfoClientDisplayName",
        @"kMRMediaRemoteNowPlayingInfoDisplayName",
        @"displayName",
        @"sourceName"
    ]);

    NSMutableDictionary *payload = [@{
        @"title": title ?: @"",
        @"artist": StringValue(result, @"kMRMediaRemoteNowPlayingInfoArtist") ?: @"",
        @"album": StringValue(result, @"kMRMediaRemoteNowPlayingInfoAlbum") ?: @"",
        @"duration": JSONNumber(DoubleValue(result, @"kMRMediaRemoteNowPlayingInfoDuration")),
        @"position": JSONNumber(position),
        @"playbackRate": JSONNumber(playbackRate)
    } mutableCopy];

    NSData *artworkData = DataValue(result, @"kMRMediaRemoteNowPlayingInfoArtworkData");
    if (artworkData.length > 0) {
        payload[@"artworkDataBase64"] = [artworkData base64EncodedStringWithOptions:0];
    }
    if (sourceBundleIdentifier.length > 0) {
        payload[@"sourceBundleIdentifier"] = sourceBundleIdentifier;
    }
    if (parentApplicationBundleIdentifier.length > 0) {
        payload[@"parentApplicationBundleIdentifier"] = parentApplicationBundleIdentifier;
    }
    if (sourceName.length > 0) {
        payload[@"sourceName"] = sourceName;
    }

    return payload;
}

static void RemoveMetadataKeys(NSMutableDictionary *payload) {
    NSArray<NSString *> *keys = @[
        @"title",
        @"artist",
        @"album",
        @"duration",
        @"position",
        @"playbackRate",
        @"artworkDataBase64",
        @"sourceName"
    ];
    for (NSString *key in keys) {
        [payload removeObjectForKey:key];
    }
}

static BOOL PayloadHasRequiredNowPlayingState(NSDictionary *payload) {
    NSString *title = payload[@"title"];
    return [title isKindOfClass:NSString.class] && title.length > 0 && payload[@"playing"] != nil;
}

static void PrintPayloadJSON(NSDictionary *payload) {
    NSMutableDictionary *output = [NSMutableDictionary dictionaryWithDictionary:payload ?: @{}];
    if (PayloadHasRequiredNowPlayingState(output)) {
        output[@"available"] = @YES;
    } else {
        [output removeAllObjects];
        output[@"available"] = @NO;
    }
    NSString *json = JSONString(output);
    printf("%s\n", json.UTF8String);
    fflush(stdout);
}

const char *notch_media_remote_get_json(void) {
    @autoreleasepool {
        LoadMediaRemote();
        if (getNowPlayingInfoFunction == NULL) {
            return strdup("{\"available\":false,\"error\":\"MediaRemote unavailable\"}");
        }

        dispatch_queue_t queue = dispatch_queue_create("notch-command-center.media-remote-adapter", DISPATCH_QUEUE_SERIAL);
        dispatch_semaphore_t semaphore = dispatch_semaphore_create(0);
        __block NSDictionary *result = nil;

        NowPlayingInfoCallback callback = ^(CFDictionaryRef info) {
            if (info != NULL) {
                result = CFBridgingRelease(CFRetain(info));
            }
            dispatch_semaphore_signal(semaphore);
        };

        getNowPlayingInfoFunction(queue, callback);
        if (dispatch_semaphore_wait(semaphore, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC))) != 0) {
            return strdup("{\"available\":false,\"error\":\"timeout\"}");
        }

        NSString *title = StringValue(result, @"kMRMediaRemoteNowPlayingInfoTitle");
        if (title.length == 0) {
            return strdup("{\"available\":false}");
        }

        double playbackRate = SafeJSONDouble(DoubleValue(result, @"kMRMediaRemoteNowPlayingInfoPlaybackRate"));
        __block BOOL isPlaying = playbackRate > 0;
        if (getNowPlayingApplicationIsPlayingFunction != NULL) {
            dispatch_semaphore_t playingSemaphore = dispatch_semaphore_create(0);
            getNowPlayingApplicationIsPlayingFunction(queue, ^(BOOL playing) {
                isPlaying = playing;
                dispatch_semaphore_signal(playingSemaphore);
            });
            dispatch_semaphore_wait(playingSemaphore, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.2 * NSEC_PER_SEC)));
        }
        double position = DoubleValue(result, @"kMRMediaRemoteNowPlayingInfoElapsedTime");
        NSDate *timestamp = DateValue(result, @"kMRMediaRemoteNowPlayingInfoTimestamp");
        if (playbackRate > 0 && timestamp != nil) {
            position += NSDate.date.timeIntervalSince1970 - timestamp.timeIntervalSince1970;
        }
        position = SafeJSONDouble(position);

        NSString *sourceBundleIdentifier = FirstStringValue(result, @[
            @"kMRMediaRemoteNowPlayingInfoClientBundleIdentifier",
            @"kMRMediaRemoteNowPlayingInfoParentApplicationBundleIdentifier",
            @"kMRMediaRemoteNowPlayingInfoBundleIdentifier",
            @"bundleIdentifier",
            @"parentApplicationBundleIdentifier",
            @"sourceBundleIdentifier"
        ]);
        NSString *sourceName = FirstStringValue(result, @[
            @"kMRMediaRemoteNowPlayingInfoClientDisplayName",
            @"kMRMediaRemoteNowPlayingInfoDisplayName",
            @"displayName",
            @"sourceName"
        ]) ?: @"System";

        NSMutableDictionary *payload = [@{
            @"available": @YES,
            @"title": title,
            @"artist": StringValue(result, @"kMRMediaRemoteNowPlayingInfoArtist") ?: @"",
            @"album": StringValue(result, @"kMRMediaRemoteNowPlayingInfoAlbum") ?: @"",
            @"duration": JSONNumber(DoubleValue(result, @"kMRMediaRemoteNowPlayingInfoDuration")),
            @"position": JSONNumber(position),
            @"playbackRate": JSONNumber(playbackRate),
            @"playing": @(isPlaying),
            @"sourceName": sourceName
        } mutableCopy];

        NSData *artworkData = DataValue(result, @"kMRMediaRemoteNowPlayingInfoArtworkData");
        if (artworkData.length > 0) {
            payload[@"artworkDataBase64"] = [artworkData base64EncodedStringWithOptions:0];
        }
        if (sourceBundleIdentifier.length > 0) {
            payload[@"sourceBundleIdentifier"] = sourceBundleIdentifier;
        }
        NSString *parentApplicationBundleIdentifier = FirstStringValue(result, @[
            @"kMRMediaRemoteNowPlayingInfoParentApplicationBundleIdentifier",
            @"parentApplicationBundleIdentifier"
        ]);
        if (parentApplicationBundleIdentifier.length > 0) {
            payload[@"parentApplicationBundleIdentifier"] = parentApplicationBundleIdentifier;
        }

        NSString *json = JSONString(payload);
        return strdup(json.UTF8String);
    }
}

static void PrintNowPlayingJSON(void) {
    const char *json = notch_media_remote_get_json();
    printf("%s\n", json);
    fflush(stdout);
    notch_media_remote_free(json);
}

// MRMediaRemotePlaybackState
static const uint32_t PlaybackStatePlaying = 1;
static const uint32_t PlaybackStatePaused = 2;

static NSDictionary *ClientPayload(id client, uint32_t state, NSDictionary *info) {
    NSMutableDictionary *payload = [MetadataPayload(info) mutableCopy];
    NSString *parentBundle = ClientStringValue(client, @selector(parentApplicationBundleIdentifier));
    NSString *bundle = ClientStringValue(client, @selector(bundleIdentifier));
    NSString *displayName = ClientStringValue(client, @selector(displayName));
    if (parentBundle.length > 0) {
        payload[@"parentApplicationBundleIdentifier"] = parentBundle;
    }
    if (bundle.length > 0) {
        payload[@"sourceBundleIdentifier"] = bundle;
    }
    if (displayName.length > 0) {
        payload[@"sourceName"] = displayName;
    }
    BOOL isPlaying = state == PlaybackStatePlaying;
    if (!isPlaying && info != nil) {
        // The rate can be left over from before the pause; time has stood still.
        payload[@"position"] = JSONNumber(DoubleValue(info, @"kMRMediaRemoteNowPlayingInfoElapsedTime"));
    }
    payload[@"playing"] = @(isPlaying);
    payload[@"available"] = @YES;
    return payload;
}

// Where the song would have started, on the clock. Steady while it plays on.
static double PayloadAnchor(NSDictionary *payload, double readAt) {
    double position = [payload[@"position"] doubleValue];
    BOOL isMoving = [payload[@"playing"] boolValue] && [payload[@"playbackRate"] doubleValue] > 0;
    return isMoving ? position - readAt : position;
}

static BOOL ClientPayloadsDiffer(NSArray<NSDictionary *> *a, double aReadAt, NSArray<NSDictionary *> *b, double bReadAt) {
    if (a == nil || a.count != b.count) {
        return YES;
    }
    for (NSUInteger index = 0; index < a.count; index++) {
        NSMutableDictionary *left = [a[index] mutableCopy];
        NSMutableDictionary *right = [b[index] mutableCopy];
        if (fabs(PayloadAnchor(left, aReadAt) - PayloadAnchor(right, bReadAt)) > 1) {
            return YES;
        }
        [left removeObjectForKey:@"position"];
        [right removeObjectForKey:@"position"];
        if (![left isEqualToDictionary:right]) {
            return YES;
        }
    }
    return NO;
}

// Reads every client that is playing or paused. Runs on `queue`, which must be serial.
static void ReadClients(dispatch_queue_t queue, NSDictionary<NSString *, NSDictionary *> *known, void (^completion)(NSArray<NSDictionary *> *)) {
    id origin = getLocalOriginFunction();
    getNowPlayingClientsFunction(queue, ^(NSArray *clients) {
        dispatch_group_t group = dispatch_group_create();
        NSMutableDictionary<NSNumber *, NSDictionary *> *payloads = [NSMutableDictionary dictionary];
        [clients enumerateObjectsUsingBlock:^(id client, NSUInteger index, __unused BOOL *stop) {
            dispatch_group_enter(group);
            getPlaybackStateForClientFunction(client, origin, queue, ^(uint32_t state) {
                if (state != PlaybackStatePlaying && state != PlaybackStatePaused) {
                    dispatch_group_leave(group);
                    return;
                }
                getNowPlayingInfoForClientFunction(client, origin, NO, queue, ^(CFDictionaryRef info) {
                    NSMutableDictionary *payload = [ClientPayload(client, state, (__bridge NSDictionary *)info) mutableCopy];
                    // Artwork is heavy; read it only for a song not seen yet.
                    NSDictionary *previous = known[payload[@"sourceBundleIdentifier"] ?: @""];
                    BOOL isSameSong = [previous[@"title"] isEqual:payload[@"title"]]
                        && [previous[@"artist"] isEqual:payload[@"artist"]]
                        && [previous[@"album"] isEqual:payload[@"album"]];
                    if ([payload[@"title"] length] == 0 || payload[@"artworkDataBase64"] != nil) {
                        payloads[@(index)] = payload;
                        dispatch_group_leave(group);
                        return;
                    }
                    if (isSameSong && previous[@"artworkDataBase64"] != nil) {
                        payload[@"artworkDataBase64"] = previous[@"artworkDataBase64"];
                        payloads[@(index)] = payload;
                        dispatch_group_leave(group);
                        return;
                    }
                    getNowPlayingInfoForClientFunction(client, origin, YES, queue, ^(CFDictionaryRef infoWithArtwork) {
                        payloads[@(index)] = infoWithArtwork == NULL
                            ? payload
                            : ClientPayload(client, state, (__bridge NSDictionary *)infoWithArtwork);
                        dispatch_group_leave(group);
                    });
                });
            });
        }];
        dispatch_group_notify(group, queue, ^{
            NSMutableArray *result = [NSMutableArray array];
            for (NSNumber *index in [payloads.allKeys sortedArrayUsingSelector:@selector(compare:)]) {
                [result addObject:payloads[index]];
            }
            completion(result);
        });
    });
}

int notch_media_remote_stream_json(void) {
    @autoreleasepool {
        LoadMediaRemote();
        if (getNowPlayingInfoFunction == NULL) {
            printf("{\"available\":false,\"error\":\"MediaRemote unavailable\"}\n");
            fflush(stdout);
            return 0;
        }

        dispatch_queue_t notificationQueue = dispatch_queue_create(
            "notch-command-center.media-remote-stream",
            DISPATCH_QUEUE_SERIAL
        );
        __block NSMutableDictionary *livePayload = [NSMutableDictionary dictionary];
        __block BOOL refreshPending = NO;
        void (^emitSnapshot)(void) = ^{
            if (PayloadHasRequiredNowPlayingState(livePayload)) {
                PrintPayloadJSON(livePayload);
            }
        };
        void (^emitUnavailable)(void) = ^{
            PrintPayloadJSON(@{});
        };

        __block NSArray<NSDictionary *> *emittedClients = nil;
        __block double emittedClientsAt = 0;
        __block double clientsRequestedAt = 0;
        void (^requestClients)(void) = ^{
            double now = NSProcessInfo.processInfo.systemUptime;
            // An app quitting midway may never answer; ask again after a while.
            if (!CanReadClients() || (clientsRequestedAt > 0 && now - clientsRequestedAt < 3)) {
                return;
            }
            clientsRequestedAt = now;
            NSMutableDictionary *known = [NSMutableDictionary dictionary];
            for (NSDictionary *payload in emittedClients) {
                known[payload[@"sourceBundleIdentifier"] ?: @""] = payload;
            }
            ReadClients(notificationQueue, known, ^(NSArray<NSDictionary *> *clients) {
                if (clientsRequestedAt != now) {
                    return;
                }
                clientsRequestedAt = 0;
                double readAt = NSProcessInfo.processInfo.systemUptime;
                if (!ClientPayloadsDiffer(emittedClients, emittedClientsAt, clients, readAt)) {
                    return;
                }
                emittedClients = clients;
                emittedClientsAt = readAt;
                printf("%s\n", JSONString(@{@"clients": clients}).UTF8String);
                fflush(stdout);
            });
        };

        __block void (^refreshAgain)(void) = ^{};
        void (^requestApplicationPID)(void) = ^{
            if (getNowPlayingApplicationPIDFunction == NULL) {
                return;
            }
            getNowPlayingApplicationPIDFunction(notificationQueue, ^(int pid) {
                if (pid <= 0) {
                    [livePayload removeAllObjects];
                    emitUnavailable();
                    return;
                }

                NSNumber *previousPID = livePayload[@"processIdentifier"];
                if (previousPID != nil && ![previousPID isEqual:@(pid)]) {
                    // Another app took over; the song read before is not its.
                    // Read again, as its own may have come in just before this.
                    [livePayload removeAllObjects];
                    refreshAgain();
                }
                livePayload[@"processIdentifier"] = @(pid);
                NSRunningApplication *application = ApplicationForProcessIdentifier(pid);
                if (application.bundleIdentifier.length > 0) {
                    livePayload[@"sourceBundleIdentifier"] = application.bundleIdentifier;
                }
                if (application.localizedName.length > 0) {
                    livePayload[@"sourceName"] = application.localizedName;
                }
                emitSnapshot();
            });
        };

        void (^requestNowPlayingClient)(void) = ^{
            if (getNowPlayingClientFunction == NULL) {
                return;
            }
            getNowPlayingClientFunction(notificationQueue, ^(id client) {
                NSString *parentBundle = ClientStringValue(client, @selector(parentApplicationBundleIdentifier));
                NSString *bundle = ClientStringValue(client, @selector(bundleIdentifier));
                NSString *displayName = ClientStringValue(client, @selector(displayName));

                if (parentBundle.length > 0) {
                    livePayload[@"parentApplicationBundleIdentifier"] = parentBundle;
                }
                if (bundle.length > 0 && livePayload[@"sourceBundleIdentifier"] == nil) {
                    livePayload[@"sourceBundleIdentifier"] = bundle;
                }
                if (displayName.length > 0 && livePayload[@"sourceName"] == nil) {
                    livePayload[@"sourceName"] = displayName;
                }
                emitSnapshot();
            });
        };

        void (^requestApplicationIsPlaying)(void) = ^{
            if (getNowPlayingApplicationIsPlayingFunction == NULL) {
                return;
            }
            getNowPlayingApplicationIsPlayingFunction(notificationQueue, ^(BOOL isPlaying) {
                livePayload[@"playing"] = @(isPlaying);
                emitSnapshot();
            });
        };

        void (^requestNowPlayingInfo)(void) = ^{
            getNowPlayingInfoFunction(notificationQueue, ^(CFDictionaryRef info) {
                NSMutableDictionary *applicationPayload = [NSMutableDictionary dictionary];
                for (NSString *key in @[
                    @"processIdentifier",
                    @"sourceBundleIdentifier",
                    @"parentApplicationBundleIdentifier",
                    @"sourceName",
                    @"playing"
                ]) {
                    id value = livePayload[key];
                    if (value != nil) {
                        applicationPayload[key] = value;
                    }
                }

                RemoveMetadataKeys(livePayload);
                NSDictionary *metadata = MetadataPayload((__bridge NSDictionary *)info);
                [livePayload addEntriesFromDictionary:metadata];
                for (NSString *key in applicationPayload) {
                    if (livePayload[key] == nil || [key isEqualToString:@"playing"]) {
                        livePayload[key] = applicationPayload[key];
                    }
                }
                emitSnapshot();
            });
        };

        void (^requestAll)(void) = ^{
            requestApplicationPID();
            requestNowPlayingClient();
            requestApplicationIsPlaying();
            requestNowPlayingInfo();
            requestClients();
        };

        void (^scheduleRefresh)(void) = ^{
            dispatch_async(notificationQueue, ^{
                if (refreshPending) {
                    return;
                }
                refreshPending = YES;
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.03 * NSEC_PER_SEC)), notificationQueue, ^{
                    refreshPending = NO;
                    requestAll();
                });
            });
        };

        refreshAgain = scheduleRefresh;

        NSArray<NSString *> *notificationNames = @[
            @"kMRMediaRemoteNowPlayingInfoDidChangeNotification",
            @"kMRMediaRemoteNowPlayingPlaybackQueueDidChangeNotification",
            @"kMRMediaRemoteNowPlayingApplicationDidChangeNotification",
            @"kMRMediaRemoteNowPlayingApplicationIsPlayingDidChangeNotification",
            @"kMRMediaRemoteNowPlayingApplicationPlaybackStateDidChangeNotification",
            @"kMRMediaRemotePickableRoutesDidChangeNotification"
        ];
        NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
        NSMutableArray *tokens = [NSMutableArray array];
        for (NSString *notificationName in notificationNames) {
            id token = [center addObserverForName:notificationName
                                           object:nil
                                            queue:nil
                                       usingBlock:^(__unused NSNotification *notification) {
                                           scheduleRefresh();
                                       }];
            [tokens addObject:token];
        }

        id terminateToken = [NSWorkspace.sharedWorkspace.notificationCenter
            addObserverForName:NSWorkspaceDidTerminateApplicationNotification
                        object:nil
                         queue:nil
                    usingBlock:^(__unused NSNotification *notification) {
                        dispatch_async(notificationQueue, ^{
                            [livePayload removeAllObjects];
                            emitUnavailable();
                            requestAll();
                        });
                    }];

        if (registerForNowPlayingNotificationsFunction != NULL) {
            registerForNowPlayingNotificationsFunction(notificationQueue);
        }
        dispatch_async(notificationQueue, ^{
            requestAll();
        });
        // Changes in an app that does not hold Now Playing are not announced,
        // so look while there is more than one and something plays.
        dispatch_source_t clientsTimer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, notificationQueue);
        dispatch_source_set_timer(clientsTimer, DISPATCH_TIME_NOW, NSEC_PER_SEC, NSEC_PER_SEC / 5);
        dispatch_source_set_event_handler(clientsTimer, ^{
            if (emittedClients.count > 1 && [[emittedClients valueForKey:@"playing"] containsObject:@YES]) {
                requestClients();
            }
        });
        dispatch_resume(clientsTimer);
        [[NSRunLoop currentRunLoop] run];
        dispatch_source_cancel(clientsTimer);
        if (unregisterForNowPlayingNotificationsFunction != NULL) {
            unregisterForNowPlayingNotificationsFunction();
        }
        for (id token in tokens) {
            [center removeObserver:token];
        }
        [NSWorkspace.sharedWorkspace.notificationCenter removeObserver:terminateToken];
        return 1;
    }
}

const char *notch_media_remote_test_json_with_numbers(double duration, double position, double playbackRate) {
    @autoreleasepool {
        NSDictionary *payload = @{
            @"available": @YES,
            @"title": @"Test",
            @"artist": @"",
            @"album": @"",
            @"duration": JSONNumber(duration),
            @"position": JSONNumber(position),
            @"playbackRate": JSONNumber(playbackRate),
            @"sourceName": @"System"
        };

        NSString *json = JSONString(payload);
        return strdup(json.UTF8String);
    }
}

int notch_media_remote_send_command(int command_id) {
    @autoreleasepool {
        LoadMediaRemote();
        if (sendCommandFunction == NULL) {
            return 0;
        }

        sendCommandFunction(command_id, NULL);
        return 1;
    }
}

void notch_media_remote_free(const char *pointer) {
    free((void *)pointer);
}

// Host-process entry point. macOS 15.4+ only answers MediaRemote requests
// from Apple platform binaries, so the app loads this dylib inside
// /usr/bin/perl (via DynaLoader) and invokes this exported XSUB after loading.
// Calling after the dylib is loaded matches the working MediaRemoteAdapter
// flow used by Atoll and avoids trying to initialize MediaRemote from a
// dynamic-loader constructor.
void notch_media_remote_perl_command(void *perlInterpreter, void *perlCV) {
    (void)perlInterpreter;
    (void)perlCV;

    const char *command = getenv("NOTCH_MEDIA_REMOTE_COMMAND");
    if (command == NULL) {
        _exit(2);
    }

    if (strcmp(command, "get") == 0) {
        const char *json = notch_media_remote_get_json();
        printf("%s\n", json);
        fflush(stdout);
        notch_media_remote_free(json);
        _exit(0);
    }

    if (strcmp(command, "stream") == 0) {
        int ok = notch_media_remote_stream_json();
        _exit(ok ? 0 : 1);
    }

    if (strncmp(command, "send:", 5) == 0) {
        int ok = notch_media_remote_send_command(atoi(command + 5));
        printf("{\"ok\":%s}\n", ok ? "true" : "false");
        fflush(stdout);
        _exit(ok ? 0 : 1);
    }

    printf("{\"available\":false,\"error\":\"Invalid command\"}\n");
    fflush(stdout);
    _exit(2);
}
