#ifndef GEOPILOT_CORE_H
#define GEOPILOT_CORE_H

#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct GpPairingListener GpPairingListener;
typedef struct GpSession GpSession;

typedef void (*GpPinCallback)(void *ctx, const char *pin);
typedef void (*GpPairingDoneCallback)(
    void *ctx,
    bool success,
    const char *updated_pairing_xml,
    const char *peer_name,
    const char *error_message
);

void gp_free_string(char *ptr);

char *gp_generate_pairing_identity(
    const char *host_name,
    char **err_out
);

char *gp_pairing_txt_records(
    const char *host_name,
    const char *identifier,
    const char *alt_irk_hex,
    char **err_out
);

GpPairingListener *gp_start_pairable_listener(
    const char *host_name,
    const char *pairing_xml,
    const char *alt_irk_hex,
    GpPinCallback pin_cb,
    GpPairingDoneCallback done_cb,
    void *ctx,
    char **err_out
);

uint16_t gp_pairing_listener_port(const GpPairingListener *listener);
void gp_pairing_listener_stop(GpPairingListener *listener);

GpSession *gp_session_connect(
    const char *host,
    uint16_t port,
    const char *pairing_xml,
    const char *sending_host,
    char **err_out
);

bool gp_session_set_location(
    const GpSession *session,
    double latitude,
    double longitude,
    char **err_out
);

bool gp_session_clear_location(
    const GpSession *session,
    char **err_out
);

bool gp_session_is_alive(const GpSession *session);
void gp_session_disconnect(GpSession *session);

#ifdef __cplusplus
}
#endif

#endif /* GEOPILOT_CORE_H */
