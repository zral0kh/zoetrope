#import "@local/zoetrope:0.1.0": audio, still, video

#set document(title: "zoetrope: every kind of media")
#set text(font: "Libertinus Serif", size: 11pt)

// A little style for the page only; a PDF ignores it.
#context if target() == "html" {
  html.elem("style", "body { max-width: 42rem; margin: 2rem auto; padding: 0 1rem; font-family: system-ui, sans-serif; line-height: 1.5 } table { border-collapse: collapse } td, th { border: 1px solid #8886; padding: .25rem .6rem; text-align: left } pre { background: #8881; padding: .6rem; overflow-x: auto } video, img, audio { margin: .5rem 0; max-width: 100% } td video, td img { width: 100% }")
}

#let demo = read("media/demo.mp4", encoding: none)
#let clip = read("media/clip.webm", encoding: none)

= zoetrope: every kind of media

This page is one plain Typst document exported with Typst's own HTML export. Videos, animated images and sounds are the browser's own `<video>`, `<img>` and `<audio>`; in the PDF made from the same file they are posters.

*Reduced motion.* If your system asks for less motion (`prefers-reduced-motion: reduce`), the video in the autoplay section does not start by itself. Animated images cannot be stopped by the page and keep playing.

== A video by name

The file is read by the browser from next to the page, so `media/demo.mp4` has to stay beside `media.html`. Without `data` there is no automatic poster, so a PDF shows a dark box with a play button.

#video("media/demo.mp4", width: 12cm, alt: "A test pattern counting up, with a tone")

```typ
#video("media/demo.mp4", width: 12cm, alt: "A test pattern counting up")
```

== A video embedded, with an automatic poster

Given the file as `data`, zoetrope decodes a frame of the MP4 (H.264) at second `at` as the poster of the PDF, and as the `poster` of the `<video>` where `at` is not `0` (the browser draws the first frame itself). With `embed: true` the file also goes into the page as a `data:` address, so the page needs nothing next to it but is a third larger than the file.

#video("media/demo.mp4", data: demo, embed: true, at: 1, width: 12cm, alt: "The same test pattern, embedded in the page")

```typ
#let demo = read("media/demo.mp4", encoding: none)
#video("media/demo.mp4", data: demo, embed: true, at: 1)
```

== A poster of your own

`poster: image(..)` is a picture you made; its path is relative to the Typst file, and the PDF shows it (the orange square). The player of the browser needs an address instead, `poster-src`, which is named, not read: here the same picture next to the page. The video itself is named, not embedded.

#video("media/demo.mp4", poster: image("media/poster.png"), poster-src: "media/poster.png", width: 12cm, alt: "A video with an orange square as its poster")

```typ
#video("media/demo.mp4", poster: image("media/poster.png"), poster-src: "media/poster.png")
```

== No poster

`poster: none` gives a dark box with a play button in the PDF. A WebM cannot be decoded by the plugin, so for it `auto` gives the same box; so does an MP4 with another codec than H.264.

#video("media/clip.webm", poster: none, width: 12cm, alt: "A WebM with a moving test pattern")

```typ
#video("media/clip.webm", poster: none)
```

== Autoplay, muted, looping

A browser starts a video by itself only without sound, so `autoplay` goes with `muted`. With `respect-motion: true` (the default) a small script after the element takes `autoplay` away and pauses the video where the reader has `prefers-reduced-motion: reduce`; the controls stay. `respect-motion: false` starts it regardless.

#video("media/demo.mp4", data: demo, autoplay: true, muted: true, loop: true, width: 12cm, alt: "The test pattern, playing in a loop")

```typ
#video("media/demo.mp4", data: demo, autoplay: true, muted: true, loop: true)
```

== Animated images

A GIF, an APNG or a WebP is an `<img>` that the browser animates. The kind comes from the extension (or `kind: "image"`). Controls, `loop`, `muted` and `autoplay` mean nothing here, and the page cannot stop them. Given as `data`, the PDF shows the first frame.

#table(
  columns: 3,
  [GIF], [APNG], [WebP],
  video("media/spin.gif", data: read("media/spin.gif", encoding: none), alt: "A GIF with a few colours"),
  video("media/pulse.apng", data: read("media/pulse.apng", encoding: none), alt: "An APNG"),
  video("media/bars.webp", data: read("media/bars.webp", encoding: none), alt: "An animated WebP"),
)

```typ
#video("media/spin.gif", data: read("media/spin.gif", encoding: none), alt: "A GIF with a few colours")
#video("media/pulse.apng")
#video("media/bars.webp")
```

== Sound

`audio` is `video` with `kind: "audio"`: the browser's `<audio>` with controls. Here are an MP3, an Ogg Vorbis and a WAV file. The PDF shows a dark bar.

MP3, 3 seconds:

#audio("media/tone.mp3", width: 12cm, alt: "A tone at 523 Hz")

Ogg Vorbis, 2 seconds:

#audio("media/tone.ogg", width: 12cm, alt: "A tone at 330 Hz")

WAV, 1 second:

#audio("media/tone.wav", width: 12cm, alt: "A tone at 262 Hz")

```typ
#audio("media/tone.mp3", alt: "A tone")
```

== A web address

A web address is left to the browser: it is neither read nor embedded when this document is compiled, and a PDF only gets a box (give `data` for a poster). The address below is an example and is not used by this page.

```typ
#video("https://example.org/talks/demo.mp4", width: 8cm, poster: none)
#video("https://example.org/cat.gif", alt: "A cat on a keyboard")
```

== A still as an image

`still(data, at: 1)` is the frame of the video one second in, as an ordinary image that can go anywhere. The same call takes `image` options such as `width`.

#still(demo, at: 1, width: 6cm)

```typ
#still(demo, at: 1, width: 6cm)
```

== Size and fit

In the PDF, `width` is a length or a ratio (default the whole line); the height is `auto`, the width over `aspect` (default `16 / 9`), or a `height` of your own. `fit` is `"contain"` (the picture is whole, with bars) or `"cover"` (it fills the box and is cropped; default `"contain"`). In the HTML these become inline style only where they are given; otherwise the stylesheet of the page decides, and the element has the class `zoetrope` to find it by.

#table(
  columns: 3,
  [`aspect: 1`, `fit: "contain"`], [`aspect: 1`, `fit: "cover"`], [`width: 4cm, height: 2cm`],
  video("media/demo.mp4", data: demo, width: 100%, aspect: 1, fit: "contain", alt: "Square, contained"),
  video("media/demo.mp4", data: demo, width: 100%, aspect: 1, fit: "cover", alt: "Square, covered"),
  video("media/demo.mp4", data: demo, width: 4cm, height: 2cm, fit: "cover", alt: "Four by two centimetres"),
)

== Captions and several files

`captions` are `track` elements, given as the address of a WebVTT file or as a dictionary (`src`, `lang`, `label`, `kind`, `default`, `data`). An array as `src` gives the browser several files to choose the first it can play from. Both are named, not read, and a PDF has no use for them. A caption with `data: read("demo.vtt")` is put into the page, as the video is with `embed: true`.

#video(("media/clip.webm", "media/demo.mp4"), data: demo, poster: none, width: 12cm, captions: (src: "media/demo.vtt", lang: "en", label: "English", kind: "subtitles", default: true), alt: "A test pattern with subtitles")

```typ
#video(
  ("media/clip.webm", "media/demo.mp4"),
  captions: (src: "media/demo.vtt", lang: "en", label: "English", kind: "subtitles", default: true),
)
```

== Attributes and style

Any other named argument is an attribute of the element: `true` is the bare attribute, `false` leaves it out, and `class` and `style` are added to what zoetrope makes. `preload` and `playsinline` are options of their own (`playsinline` follows `autoplay` unless it is given: an iPhone does not start an autoplaying video without it).

#video("media/demo.mp4", data: demo, width: 12cm, preload: "none", id: "attributes-demo", class: "mine", crossorigin: "anonymous", alt: "A video with its own id and class")

```typ
#video("media/demo.mp4", preload: "none", id: "attributes-demo", class: "mine", crossorigin: "anonymous")
```

== Alt text

`alt` is the `aria-label` of a video or an audio player and the `alt` of an image. Without it an image gets `alt=""`, which marks it as decoration. Say what the video shows.

== The options

#table(
  columns: (auto, auto, 1fr),
  table.header[Option][Default][Meaning],
  [`src`], [], [A path next to the page, or a web address; an array gives several files.],
  [`data`], [`none`], [The file as bytes; gives the poster and allows `embed`.],
  [`embed`], [`false`], [Put the file into the page as a `data:` address.],
  [`poster`], [`auto`], [`auto`, `none` or an `image(..)`: what a PDF shows.],
  [`poster-src`], [`none`], [The poster of the browser's player, as an address.],
  [`at`], [`0`], [Second of the automatic poster.],
  [`width`, `height`], [`auto`], [Size; in a PDF the line and `aspect`, in HTML the page.],
  [`aspect`], [`auto`], [Width over height (`16 / 9` in a PDF).],
  [`fit`], [`auto`], [`"contain"` or `"cover"` (`"contain"` in a PDF).],
  [`kind`], [`auto`], [`"video"`, `"image"` or `"audio"`; from the extension.],
  [`loop`, `muted`, `autoplay`], [`false`], [Browser behaviour; not for images.],
  [`playsinline`], [`auto`], [Play where it is on a phone; follows `autoplay`.],
  [`preload`], [`auto`], [`"none"`, `"metadata"` or `"auto"`; the browser chooses by default.],
  [`controls`], [`true`], [Show the player controls.],
  [`captions`], [`()`], [Tracks of captions or subtitles.],
  [`respect-motion`], [`true`], [`autoplay` gives way to `prefers-reduced-motion`.],
  [`alt`], [`none`], [Label or alternative text.],
  [`..attributes`], [], [Any other named argument is an attribute of the element.],
)

Supported files: video (mp4, m4v, webm, ogv, mov), image (gif, apng, webp, avif) and audio (mp3, m4a, aac, ogg, oga, opus, wav, flac).
