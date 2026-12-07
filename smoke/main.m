#include "libgenesisplus/shared.h"
#include "libgenesisplus/libretro.h"
@import libgenesisplus;

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

// Boots a generated Mega Drive ROM through the libretro API, directly and through an M3U
// playlist, and checks that frames come out. Provenance's bridge also reads the engine's
// globals through these headers, so the test touches them too.

static unsigned frames;
static char directory[] = "/tmp/genesisplus-smoke-XXXXXX";

static bool environment(unsigned command, void *data) {
    switch (command) {
    case RETRO_ENVIRONMENT_GET_SYSTEM_DIRECTORY:
    case RETRO_ENVIRONMENT_GET_SAVE_DIRECTORY:
        *(const char **)data = directory;
        return true;
    case RETRO_ENVIRONMENT_SET_PIXEL_FORMAT:
        return true;
    default:
        return false;
    }
}

static void video(const void *data, unsigned width, unsigned height, size_t pitch) {
    if (data && width && height && pitch) {
        frames++;
    }
}
static void audio(int16_t left, int16_t right) {}
static size_t audio_batch(const int16_t *data, size_t count) { return count; }
static void poll(void) {}
static int16_t state(unsigned port, unsigned device, unsigned index, unsigned id) { return 0; }

// 128 KB cartridge: Mega Drive header, reset vector to an infinite loop.
static int write_rom(const char *path) {
    enum { size = 0x20000 };
    unsigned char *rom = calloc(1, size);
    if (!rom) {
        return 0;
    }
    const unsigned char vectors[] = {0x00, 0xFF, 0xFE, 0x00, 0x00, 0x00, 0x02, 0x00};
    memcpy(rom, vectors, sizeof vectors);
    memcpy(rom + 0x100, "SEGA MEGA DRIVE ", 16);
    memcpy(rom + 0x1F0, "JUE", 3);
    rom[0x200] = 0x60; // bra.s *
    rom[0x201] = 0xFE;
    FILE *file = fopen(path, "wb");
    int written = file && fwrite(rom, 1, size, file) == size;
    if (file) {
        fclose(file);
    }
    free(rom);
    return written;
}

static int boot(const char *path) {
    struct retro_game_info game = {.path = path};
    retro_init();
    if (!retro_load_game(&game)) {
        retro_deinit();
        return 0;
    }
    frames = 0;
    for (int i = 0; i < 10; i++) {
        retro_run();
    }
    retro_unload_game();
    retro_deinit();
    return frames == 10;
}

int main(void) {
    struct retro_system_info info = {0};
    retro_get_system_info(&info);
    if (retro_api_version() != RETRO_API_VERSION || info.library_name == 0) {
        return 1;
    }
    if (&bitmap == 0 || &config == 0 || &input == 0) {
        return 2;
    }
    if (!mkdtemp(directory)) {
        return 3;
    }
    retro_set_environment(environment);
    retro_set_video_refresh(video);
    retro_set_audio_sample(audio);
    retro_set_audio_sample_batch(audio_batch);
    retro_set_input_poll(poll);
    retro_set_input_state(state);

    char rom[256], playlist[256];
    snprintf(rom, sizeof rom, "%s/smoke.md", directory);
    snprintf(playlist, sizeof playlist, "%s/smoke.m3u", directory);
    if (!write_rom(rom)) {
        return 4;
    }
    FILE *m3u = fopen(playlist, "w");
    if (!m3u) {
        return 5;
    }
    fputs("\n# comment line\r\nsmoke.md\n", m3u);
    fclose(m3u);

    int result = !boot(rom) ? 6 : !boot(playlist) ? 7 : 0;
    unlink(playlist);
    unlink(rom);
    rmdir(directory);
    if (result == 0) {
        printf("Booted the generated ROM directly and through an M3U playlist\n");
    }
    return result;
}
