#ifndef FROSTCLICK_FFI_H
#define FROSTCLICK_FFI_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct FrostClickBuffer {
    uint8_t *ptr;
    size_t len;
} FrostClickBuffer;

uint32_t frostclick_abi_version(void);

FrostClickBuffer frostclick_version(void);

FrostClickBuffer frostclick_build_menu(
    const uint8_t *snapshot_ptr,
    size_t snapshot_len,
    const uint8_t *context_ptr,
    size_t context_len
);

FrostClickBuffer frostclick_validate_action(
    const uint8_t *request_ptr,
    size_t request_len,
    const uint8_t *latest_ptr,
    size_t latest_len
);

FrostClickBuffer frostclick_create_text_at_fd(
    int32_t dir_fd,
    const uint8_t *template_ptr,
    size_t template_len
);

void frostclick_free_buffer(FrostClickBuffer buf);

#ifdef __cplusplus
}
#endif

#endif /* FROSTCLICK_FFI_H */
