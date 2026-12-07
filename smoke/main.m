#include "libgenesisplus/shared.h"
#include "libgenesisplus/libretro.h"
@import libgenesisplus;

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

// Consumers must see the engine's build configuration through the headers alone,
// or their view of structures such as t_config differs from the library's.
#if !defined(HAVE_YM3438_CORE) || !defined(HAVE_OPLL_CORE) || !defined(USE_32BPP_RENDERING)
#error "genesisplus_config.h did not reach the consumer through the engine headers"
#endif

// Boots a generated Mega Drive ROM through the libretro API, directly and through an M3U
// playlist, and checks that frames come out. Provenance's bridge also reads the engine's
// globals through these headers, so the test touches them too.

static unsigned frames;
static size_t bad_pitches;
static int pixel_format = -1;
static struct retro_disk_control_callback disks;
static char directory[] = "/tmp/genesisplus-smoke-XXXXXX";

static bool environment(unsigned command, void *data) {
    switch (command) {
    case RETRO_ENVIRONMENT_GET_SYSTEM_DIRECTORY:
    case RETRO_ENVIRONMENT_GET_SAVE_DIRECTORY:
        *(const char **)data = directory;
        return true;
    case RETRO_ENVIRONMENT_SET_PIXEL_FORMAT:
        pixel_format = *(const enum retro_pixel_format *)data;
        return pixel_format == RETRO_PIXEL_FORMAT_XRGB8888;
    case RETRO_ENVIRONMENT_SET_DISK_CONTROL_INTERFACE:
        disks = *(const struct retro_disk_control_callback *)data;
        return true;
    default:
        return false;
    }
}

static void video(const void *data, unsigned width, unsigned height, size_t pitch) {
    if (data && width && height && pitch) {
        frames++;
        // The engine renders 32-bit pixels into a buffer bitmap.pitch bytes wide.
        if (pitch != (size_t)bitmap.pitch || width * sizeof(uint32_t) > pitch) {
            bad_pitches++;
        }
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
    // Backup RAM declared at $200001-$20FFFF, odd bytes.
    const unsigned char backup_ram[] = {'R', 'A', 0xF8, 0x20, 0x00, 0x20, 0x00, 0x01, 0x00, 0x20, 0xFF, 0xFF};
    memcpy(rom + 0x1B0, backup_ram, sizeof backup_ram);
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

// The disc callbacks only act on Mega-CD, so the playlist's cartridge stands in for one.
static int edit_disc_list(void) {
    int hardware = system_hw;
    system_hw = SYSTEM_MCD;
    cdd.loaded = 1; // the first entry counts as the inserted disc, tray closed
    cdd.status = CD_STOP;
    struct retro_game_info pathless = {0};
    struct retro_game_info missing = {.path = "/nonexistent/disc.cue"};
    int ok = disks.get_num_images() == 3 && disks.get_image_index() == 0 &&
        // a failed replacement keeps the entry
        !disks.replace_image_index(1, &pathless) && disks.get_num_images() == 3 &&
        // removing an entry before the last one closes the gap and keeps the selection
        disks.replace_image_index(1, NULL) && disks.get_num_images() == 2 &&
        disks.get_image_index() == 0 && cdd.loaded &&
        // removing the selected entry leaves no disc selected
        disks.replace_image_index(0, NULL) && disks.get_num_images() == 1 &&
        !cdd.loaded && cdd.status == NO_DISC && disks.get_image_index() == disks.get_num_images() &&
        // a slot added and filled afterwards is not inserted until it is selected
        disks.add_image_index() && disks.replace_image_index(1, &missing) &&
        disks.get_num_images() == 2 && !cdd.loaded;
    system_hw = hardware;
    return ok;
}

static int boot_with_discs(const char *path) {
    struct retro_game_info game = {.path = path};
    retro_init();
    if (!retro_load_game(&game)) {
        retro_deinit();
        return 0;
    }
    int ok = edit_disc_list();
    retro_unload_game();
    retro_deinit();
    return ok;
}

static unsigned count_discs(const char *path) {
    struct retro_game_info game = {.path = path};
    retro_init();
    if (!retro_load_game(&game)) {
        retro_deinit();
        return 0;
    }
    unsigned count = disks.get_num_images();
    retro_unload_game();
    retro_deinit();
    return count;
}

static int boot(const char *path) {
    struct retro_game_info game = {.path = path};
    retro_init();
    if (!retro_load_game(&game)) {
        retro_deinit();
        return 0;
    }
    frames = 0;
    bad_pitches = 0;
    for (int i = 0; i < 10; i++) {
        retro_run();
    }
    // Backup RAM that is all 0xff reports its full size: an erased save must still be written.
    size_t unsaved = sram.on ? retro_get_memory_size(RETRO_MEMORY_SAVE_RAM) : 0;
    int sram_declared = sram.on;
    retro_unload_game();
    retro_deinit();
    return frames == 10 && bad_pitches == 0 && pixel_format == RETRO_PIXEL_FORMAT_XRGB8888 &&
        sram_declared && unsaved == 0x10000;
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

    char rom[256], playlist[256], absolute_playlist[256], disc_playlist[256], exact_playlist[256],
        crlf_playlist[256];
    snprintf(rom, sizeof rom, "%s/smoke.md", directory);
    snprintf(playlist, sizeof playlist, "%s/smoke.m3u", directory);
    snprintf(absolute_playlist, sizeof absolute_playlist, "%s/absolute.m3u", directory);
    snprintf(disc_playlist, sizeof disc_playlist, "%s/discs.m3u", directory);
    snprintf(exact_playlist, sizeof exact_playlist, "%s/exact.m3u", directory);
    snprintf(crlf_playlist, sizeof crlf_playlist, "%s/crlf.m3u", directory);
    if (!write_rom(rom)) {
        return 4;
    }
    FILE *m3u = fopen(playlist, "w");
    if (!m3u) {
        return 5;
    }
    fputs("\n# comment line\r\nsmoke.md\n", m3u);
    fclose(m3u);

    // An entry too long to read is skipped whole, and an absolute entry is used as written.
    m3u = fopen(absolute_playlist, "w");
    if (!m3u) {
        return 8;
    }
    for (int i = 0; i < 5000; i++) {
        fputc('x', m3u);
    }
    fprintf(m3u, "\n%s\n", rom);
    fclose(m3u);

    // A last entry that exactly fills the line buffer, with no newline, is kept. It is never
    // opened: Darwin refuses paths longer than 1024 bytes.
    enum { line_buffer = 4096 };
    char exact[line_buffer];
    memset(exact, 'x', line_buffer - 1);
    exact[line_buffer - 1] = 0;
    m3u = fopen(exact_playlist, "w");
    if (!m3u) {
        return 12;
    }
    fprintf(m3u, "smoke.md\n%s", exact);
    fclose(m3u);
    // The same entry ending in CRLF is kept too.
    m3u = fopen(crlf_playlist, "w");
    if (!m3u) {
        return 14;
    }
    fprintf(m3u, "smoke.md\r\n%s\r\n", exact);
    fclose(m3u);

    m3u = fopen(disc_playlist, "w");
    if (!m3u) {
        return 10;
    }
    fputs("smoke.md\nsecond.cue\nthird.cue\n", m3u);
    fclose(m3u);

    int result = !boot(rom) ? 6 : !boot(playlist) ? 7 : !boot(absolute_playlist) ? 9 :
        !boot_with_discs(disc_playlist) ? 11 : count_discs(exact_playlist) != 2 ? 13 :
        count_discs(crlf_playlist) != 2 ? 15 : 0;
    unlink(crlf_playlist);
    unlink(exact_playlist);
    unlink(disc_playlist);
    unlink(absolute_playlist);
    unlink(playlist);
    unlink(rom);
    rmdir(directory);
    if (result == 0) {
        printf("Booted the generated ROM directly and through relative and absolute M3U playlists, and edited the disc list\n");
    }
    return result;
}
