import { useEffect, useState } from "react";
import { useMedia, usePlayer } from "@videojs/react";
import { Button } from "@/components/videojs/ui/button";
import "./postroll.css";

const LOAD_SECONDS_BEFORE_END = 30;

// Keeps the options of this page that select the player.
function talkUrl(url) {
  const params = new URLSearchParams();
  const current = new URLSearchParams(window.location.search);
  for (const name of ["player", "mirror"]) {
    if (current.has(name)) params.set(name, current.get(name));
  }
  return params.size ? `${url}?${params}` : url;
}

// Loads the talks shortly before the end, as most visitors never get there.
function useTalks(src) {
  const media = useMedia();
  const [talks, setTalks] = useState([]);

  useEffect(() => {
    if (!media) return;
    const controller = new AbortController();
    const { signal } = controller;
    let requested = false;

    const load = async () => {
      const remaining = media.duration - media.currentTime;
      if (requested || !(remaining < LOAD_SECONDS_BEFORE_END)) return;
      requested = true;
      try {
        const response = await fetch(`${src}?format=json`, { signal });
        if (!response.ok) throw new Error(`HTTP ${response.status}`);
        setTalks(await response.json());
      } catch (error) {
        if (!signal.aborted) console.warn("Could not load more talks", error);
      }
    };

    media.addEventListener("timeupdate", load, { signal });
    return () => controller.abort();
  }, [media, src]);

  return talks;
}

// The skin listens for taps on the whole player, which would start the video again
// when missing a card.
function ignoreGestures(element) {
  const stop = (event) => event.stopPropagation();
  element.addEventListener("pointerup", stop);
  return () => element.removeEventListener("pointerup", stop);
}

// Suggests other talks when the video has ended, until it is played again.
export function Postroll({ src }) {
  const talks = useTalks(src);
  const ended = usePlayer((state) => state.ended);
  const [closed, setClosed] = useState(false);
  if (!ended && closed) setClosed(false);
  if (!ended || closed || !talks.length) return null;

  return (
    <section
      ref={ignoreGestures}
      className="postroll-overlay"
      aria-label="More talks"
    >
      <header className="postroll-header">
        <span>More talks</span>
        <Button type="button" onClick={() => setClosed(true)}>
          Close
        </Button>
      </header>
      <ul className="postroll-talks">
        {talks.map(({ title, url, thumb, persons, duration }) => (
          <li key={url}>
            <a href={talkUrl(url)} className="postroll-talk">
              <span className="postroll-thumb">
                {thumb && <img src={thumb} alt="" />}
                {duration >= 60 && (
                  <span className="postroll-duration">
                    {Math.floor(duration / 60)} min
                  </span>
                )}
              </span>
              <span className="postroll-text">
                <span className="postroll-title">{title}</span>
                <span className="postroll-persons">{persons.join(", ")}</span>
              </span>
            </a>
          </li>
        ))}
      </ul>
    </section>
  );
}
