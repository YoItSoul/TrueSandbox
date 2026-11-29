--!strict

local bones: { [string]: string } = {
    Hips = "pelvis",
    Spine = "spine_01",
    Chest = "spine_02",
    UpperChest = "spine_03",
    Neck = "neck_01",
    Head = "Head",
}

local LIMBS: { [string]: string } = {
    Shoulder = "clavicle",
    UpperArm = "upperarm",
    LowerArm = "lowerarm",
    Hand = "hand",
    ThumbMetacarpal = "thumb_01",
    ThumbProximal = "thumb_02",
    ThumbDistal = "thumb_03",
    IndexProximal = "index_01",
    IndexIntermediate = "index_02",
    IndexDistal = "index_03",
    MiddleProximal = "middle_01",
    MiddleIntermediate = "middle_02",
    MiddleDistal = "middle_03",
    RingProximal = "ring_01",
    RingIntermediate = "ring_02",
    RingDistal = "ring_03",
    LittleProximal = "pinky_01",
    LittleIntermediate = "pinky_02",
    LittleDistal = "pinky_03",
    UpperLeg = "thigh",
    LowerLeg = "calf",
    Foot = "foot",
    Toes = "ball",
}

local SIDES: { [string]: string } = { Left = "_l", Right = "_r" }

for side, suffix in SIDES do
    for humanoid, bone in LIMBS do
        bones[side .. humanoid] = bone .. suffix
    end
end

return Animation.defineRig("quaternius", bones)
