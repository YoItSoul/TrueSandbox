-- A mod's tests, in its tests/ folder (`godot --headless -- --test-mods <folder>`). Each file runs
-- in a fresh server game of its own, with the mod and its dependencies and no map, and these exist
-- only there.

-- One test case, handed to its body. check and equal record a failure and carry on; fail records
-- one and ends the case. after runs a callback later, in game time, and the case then waits for
-- done(). A case that never calls after ends when its body returns.
declare extern type TestCase with -- experimental
    function check(self, condition: boolean, message: string?): () -- experimental
    function equal(self, actual: any, expected: any, message: string?): () -- experimental
    function fail(self, message: string): () -- experimental
    function after(self, seconds: number, callback: () -> ()): () -- experimental
    function done(self): () -- experimental
end

-- How long a case may take, in seconds of game time: 30 when left out.
export type TestOptions = { -- experimental
    read seconds: number?, -- experimental
}

-- case adds a test case, while the file loads. Cases in one file run in order, in the same world.
declare Tests: { -- experimental
    case: (name: string, body: (test: TestCase) -> (), options: TestOptions?) -> (), -- experimental
} -- experimental
