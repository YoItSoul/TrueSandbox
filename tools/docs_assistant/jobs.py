"""Answers that keep going when the visitor's page changes.

Following a link to one of the pages an answer cites loads a new page, and that ends the request
the old page was reading the answer from. So each question is a job, worked on by a thread of
its own, and its events are kept: whoever asked can pick them up again from
/assistant/result/<id>, from the start or from where they left off, while it's still going and
for JOB_KEEP_SECONDS after. A job's id is random and long, so only the page that asked has it.
"""

import secrets
import threading
import time

JOB_KEEP_SECONDS = 600
MOST_JOBS = 300
ID_BYTES = 18


class Job:
    def __init__(self):
        self.id = secrets.token_urlsafe(ID_BYTES)
        self.events: list[dict] = []
        self.done = False
        self.finished_at = 0.0
        self.changed = threading.Condition()

    def add(self, event: dict):
        with self.changed:
            self.events.append(event)
            self.changed.notify_all()

    def finish(self):
        with self.changed:
            self.done, self.finished_at = True, time.monotonic()
            self.changed.notify_all()

    def wait_from(self, start: int, most_seconds: float) -> tuple[list[dict], bool]:
        """The events after `start`, waiting up to `most_seconds` for one if there are none yet,
        and whether the job is done."""
        with self.changed:
            if len(self.events) <= start and not self.done:
                self.changed.wait(most_seconds)
            return self.events[start:], self.done


class Jobs:
    def __init__(self):
        self.lock = threading.Lock()
        self.by_id: dict[str, Job] = {}

    def create(self) -> Job:
        job = Job()
        with self.lock:
            self.sweep()
            self.by_id[job.id] = job
        return job

    def get(self, job_id: str) -> Job | None:
        with self.lock:
            return self.by_id.get(job_id)

    def sweep(self):
        """Forgets jobs finished more than JOB_KEEP_SECONDS ago, and the oldest finished ones past
        MOST_JOBS. A job still going is never forgotten."""
        now = time.monotonic()
        finished = [job for job in self.by_id.values() if job.done]
        stale = {job.id for job in finished if now - job.finished_at > JOB_KEEP_SECONDS}
        extra = len(self.by_id) - len(stale) - MOST_JOBS
        oldest = sorted((job for job in finished if job.id not in stale), key=lambda job: job.finished_at)
        stale |= {job.id for job in oldest[: max(0, extra)]}
        for job_id in stale:
            del self.by_id[job_id]
