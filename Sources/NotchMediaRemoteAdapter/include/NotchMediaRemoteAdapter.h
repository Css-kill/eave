#ifndef NotchMediaRemoteAdapter_h
#define NotchMediaRemoteAdapter_h

const char *notch_media_remote_get_json(void);
int notch_media_remote_send_command(int command_id);
void notch_media_remote_free(const char *pointer);

#endif
