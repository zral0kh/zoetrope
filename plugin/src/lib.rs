//! The functions of zoetrope that Typst cannot do by itself, as a plugin that runs in Typst at
//! compile time: base64 for putting a file into a page, a still of a video for the export that
//! cannot play it, and a short fingerprint of a file to tell two files of one name apart.

use std::io::Cursor;

use rust_h264::decoder::{Frame, OrderedDecoder};
use rust_h264::nal::{parse_annex_b, parse_avcc};
use wasm_minimal_protocol::{initiate_protocol, wasm_func};

initiate_protocol!();

/// The bytes as base64 text, for a `data:` address.
#[wasm_func]
pub fn base64(data: &[u8]) -> Result<Vec<u8>, String> {
    use base64::Engine;
    Ok(base64::engine::general_purpose::STANDARD
        .encode(data)
        .into_bytes())
}

/// A fingerprint of a file as 16 hex digits (FNV-1a), which is not a defence against anyone but tells
/// two different files apart.
#[wasm_func]
pub fn fingerprint(data: &[u8]) -> Vec<u8> {
    let hash = data.iter().fold(0xcbf29ce484222325u64, |hash, byte| {
        (hash ^ u64::from(*byte)).wrapping_mul(0x100000001b3)
    });
    format!("{hash:016x}").into_bytes()
}

/// A still of a video as a PNG: the frame that is shown at `at` milliseconds, or the last if the
/// video is shorter. `at` is given as text. Only MP4 with H.264 is understood. A file that cannot be
/// read gives no bytes at all, not an error, because Typst cannot catch an error and a poster is
/// never worth failing the document for (an HEVC video from a phone is a `.mov` like any other).
#[wasm_func]
pub fn poster(video: &[u8], at: &[u8]) -> Result<Vec<u8>, String> {
    let at: u64 = std::str::from_utf8(at)
        .map_err(|_| "the time is not text")?
        .trim()
        .parse::<f64>()
        .map_err(|_| "the time is not a number of milliseconds")? as u64;
    match decode_frame(video, at).and_then(|frame| encode_png(&frame)) {
        Ok(png) => Ok(png),
        Err(_) => Ok(Vec::new()),
    }
}

/// The decoded frame at a time of an MP4 with H.264.
pub fn decode_frame(video: &[u8], at: u64) -> Result<Frame, String> {
    if video.len() < 12 || &video[4..8] != b"ftyp" {
        return Err("only MP4 (or MOV) video is understood for a poster".into());
    }
    let mut reader = mp4::Mp4Reader::read_header(Cursor::new(video), video.len() as u64)
        .map_err(|error| format!("not an MP4 that can be read: {error}"))?;
    let track = reader
        .tracks()
        .values()
        .find(|track| matches!(track.track_type(), Ok(mp4::TrackType::Video)))
        .ok_or("the video has no video track")?;
    if track.media_type().ok() != Some(mp4::MediaType::H264) {
        return Err("only H.264 video is understood for a poster".into());
    }
    let track_id = track.track_id();
    let count = track.sample_count();
    let timescale = u64::from(track.timescale());
    let length_size = usize::from(
        track
            .trak
            .mdia
            .minf
            .stbl
            .stsd
            .avc1
            .as_ref()
            .ok_or("the video has no avc1 entry")?
            .avcc
            .length_size_minus_one,
    ) + 1;
    // The edit list says where the picture starts in the media, which is after the first frames
    // when there are frames that are shown before others are decoded (B-frames). An empty edit (a
    // pause before the media starts) has the time -1, which the crate reads as `u64::MAX`.
    let skip = track
        .trak
        .edts
        .as_ref()
        .and_then(|edts| edts.elst.as_ref())
        .and_then(|elst| {
            elst.entries
                .iter()
                .find(|entry| entry.media_time != u64::MAX)
        })
        .map_or(0, |entry| entry.media_time);
    let sets: Vec<Vec<u8>> = {
        let avcc = &track.trak.mdia.minf.stbl.stsd.avc1.as_ref().unwrap().avcc;
        avcc.sequence_parameter_sets
            .iter()
            .chain(avcc.picture_parameter_sets.iter())
            .map(|set| set.bytes.clone())
            .collect()
    };

    let mut decoder = OrderedDecoder::<u64>::new();
    // The parameter sets, as Annex B, which is what the decoder takes besides length-prefixed.
    let mut annex = Vec::new();
    for set in &sets {
        annex.extend_from_slice(&[0, 0, 0, 1]);
        annex.extend_from_slice(set);
    }
    for nal in parse_annex_b(&annex) {
        decoder
            .decode_nal_with_meta(&nal, 0)
            .map_err(|error| format!("{error:?}"))?;
    }

    let mut last = None;
    for id in 1..=count {
        let Some(sample) = reader
            .read_sample(track_id, id)
            .map_err(|error| format!("cannot read a sample: {error}"))?
        else {
            break;
        };
        let ticks = sample.start_time as i64 + i64::from(sample.rendering_offset) - skip as i64;
        let pts_ms = ticks.max(0) as u64 * 1000 / timescale;
        for nal in parse_avcc(&sample.bytes, length_size) {
            for (frame, frame_pts) in decoder
                .decode_nal_with_meta(&nal, pts_ms)
                .map_err(|error| format!("{error:?}"))?
            {
                if frame_pts >= at {
                    return Ok(frame);
                }
                last = Some(frame);
            }
        }
    }
    for (frame, frame_pts) in decoder.flush_with_meta() {
        if frame_pts >= at {
            return Ok(frame);
        }
        last = Some(frame);
    }
    last.ok_or_else(|| "no frame could be decoded".into())
}

/// The frame as RGB, with the matrix of BT.601 for small pictures and of BT.709 for the others,
/// limited range, which is what H.264 is without a statement to the contrary.
fn to_rgb(frame: &Frame) -> Vec<u8> {
    let (width, height) = (frame.width as usize, frame.height as usize);
    let (kr, kb) = if height > 576 {
        (0.2126, 0.0722)
    } else {
        (0.299, 0.114)
    };
    let kg = 1.0 - kr - kb;
    let shift = u32::from(frame.bit_depth) - 8;
    let (cw, ch) = (
        frame.chroma_width() as usize,
        frame.chroma_height() as usize,
    );
    let mut rgb = Vec::with_capacity(width * height * 3);
    for row in 0..height {
        for column in 0..width {
            let y = f32::from(frame.sample(&frame.y, row * width + column) >> shift);
            let cx = (column * cw / width).min(cw - 1);
            let cy = (row * ch / height).min(ch - 1);
            let u = f32::from(frame.sample(&frame.u, cy * cw + cx) >> shift) - 128.0;
            let v = f32::from(frame.sample(&frame.v, cy * cw + cx) >> shift) - 128.0;
            let y = (y - 16.0) * (255.0 / 219.0);
            let (u, v) = (u * (255.0 / 224.0), v * (255.0 / 224.0));
            let r = y + 2.0 * (1.0 - kr) * v;
            let b = y + 2.0 * (1.0 - kb) * u;
            let g = (y - kr * r - kb * b) / kg;
            rgb.extend([r, g, b].map(|value| value.round().clamp(0.0, 255.0) as u8));
        }
    }
    rgb
}

fn encode_png(frame: &Frame) -> Result<Vec<u8>, String> {
    let mut out = Vec::new();
    {
        let mut encoder = png::Encoder::new(&mut out, frame.width, frame.height);
        encoder.set_color(png::ColorType::Rgb);
        encoder.set_depth(png::BitDepth::Eight);
        let mut writer = encoder.write_header().map_err(|error| error.to_string())?;
        writer
            .write_image_data(&to_rgb(frame))
            .map_err(|error| error.to_string())?;
    }
    Ok(out)
}
