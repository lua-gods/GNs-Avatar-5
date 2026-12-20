### Class Name: `Quaternion`

a port of ThreeJS's Quaternion class and other extra methods

# Properties

| Type     | Field | Description |     |
| -------- | ----- | ----------- | --- |
| `number` | w     | ...         |     |
| `number` | x     | ...         |     |
| `number` | y     | ...         |     |
| `number` | z     | ...         |     |

# Methods

| Returns      | Methods                                                                                                         |
| ------------ | --------------------------------------------------------------------------------------------------------------- |
| `Quaternion` | Quaternion.[new](#quaternionnewx-y-z-w)(x : number, y : number, z : number, w : number)                         |
|              | Quaternion.[new](#quaternionnewx-y-z)(x : number, y : number, z : number)                                       |
|              | Quaternion.[new](#quaternionnew)()                                                                              |
|              | Quaternion.[new](#quaternionnewvec4)(vec4 : Vector4)                                                            |
|              | Quaternion.[new](#quaternionnew)()                                                                              |
| `Quaternion` | Quaternion:[set](#quaternionsetx-y-z-w)(x : number, y : number, z : number, w : number)                         |
| `Quaternion` | Quaternion:[clone](#quaternionclone)()                                                                          |
| `Quaternion` | Quaternion:[copy](#quaternioncopyquat)(quat : Quaternion)                                                       |
| `Quaternion` | Quaternion:[setFromEular](#quaternionsetfromeulareular)(eular : Vector3)                                        |
| `Quaternion` | Quaternion:[setFromAxisAngle](#quaternionsetfromaxisangleaxis-angle)(axis : Vector3, angle : number)            |
| `Quaternion` | Quaternion:[setFromMatrix](#quaternionsetfrommatrixmatrix)(matrix : Matrix4)                                    |
| `Quaternion` | Quaternion:[setFromUnitVectors](#quaternionsetfromunitvectorsvfrom-vto)(vfrom : Vector3, vto : Vector3)         |
| `number`     | Quaternion:[angleTo](#quaternionangletoq)(q : Quaternion)                                                       |
| `Quaternion` | Quaternion:[rotateTowards](#quaternionrotatetowardsq-step)(q : Quaternion, step : number)                       |
|              | Quaternion:[identity](#quaternionidentity)()                                                                    |
| `Quaternion` | Quaternion:[invert](#quaternioninvert)()                                                                        |
| `Quaternion` | Quaternion:[conjugate](#quaternionconjugate)()                                                                  |
| `number`     | Quaternion:[dot](#quaterniondotquat)(quat : Quaternion)                                                         |
| `number`     | Quaternion:[lengthSq](#quaternionlengthsq)()                                                                    |
| `number`     | Quaternion:[length](#quaternionlength)()                                                                        |
| `Quaternion` | Quaternion:[normalize](#quaternionnormalize)()                                                                  |
| `Quaternion` | Quaternion:[multiply](#quaternionmultiplyq)(q : Quaternion)                                                     |
| `Quaternion` | Quaternion:[premultiply](#quaternionpremultiplyq)(q : Quaternion)                                               |
| `Quaternion` | Quaternion:[multiplyQuaternions](#quaternionmultiplyquaternionsa-b)(a : Quaternion, b : Quaternion)             |
| `Matrix4`    | Quaternion:[getMatrix](#quaterniongetmatrix)()                                                                  |
| `Vector3`    | Quaternion:[getEular](#quaterniongeteular)()                                                                    |
| `Quaternion` | Quaternion:[slerp](#quaternionslerpqb-t)(qb : Quaternion, t : number)                                           |
| `Quaternion` | Quaternion:[slerpQuaternions](#quaternionslerpquaternionsqa-qb-t)(qa : Quaternion, qb : Quaternion, t : number) |
| `Quaternion` | Quaternion:[random](#quaternionrandom)()                                                                        |
| `boolean`    | Quaternion:[equals](#quaternionequalsq)(q : Quaternion)                                                         |
| `Vector4`    | Quaternion:[getVector](#quaterniongetvector)()                                                                  |

## `Quaternion.new(x, y, z, w)`

### Arguments

- `number` `x`

- `number` `y`

- `number` `z`

- `number` `w`

### Returns `Quaternion`

## `Quaternion.new(x, y, z)`

### Arguments

- `number` `x`

- `number` `y`

- `number` `z`

## `Quaternion.new()`

## `Quaternion.new(vec4)`

### Arguments

- `Vector4` `vec4`

## `Quaternion.new()`

## `Quaternion:set(x, y, z, w)`

### Arguments

- `number` `x`

- `number` `y`

- `number` `z`

- `number` `w`

### Returns `Quaternion`

## `Quaternion:clone()`

### Returns `Quaternion`

## `Quaternion:copy(quat)`

### Arguments

- `Quaternion` `quat`

### Returns `Quaternion`

## `Quaternion:setFromEular(eular)`

Sets the Quaternion from euler angles, in degrees (ZYX order)

### Arguments

- `Vector3` `eular`

### Returns `Quaternion`

## `Quaternion:setFromAxisAngle(axis, angle)`

### Arguments

- `Vector3` `axis`

- `number` `angle`

### Returns `Quaternion`

## `Quaternion:setFromMatrix(matrix)`

Sets the Quaternion from the rotation component of a matrix

### Arguments

- `Matrix4` `matrix`

### Returns `Quaternion`

## `Quaternion:setFromUnitVectors(vfrom, vto)`

### Arguments

- `Vector3` `vfrom`

- `Vector3` `vto`

### Returns `Quaternion`

## `Quaternion:angleTo(q)`

### Arguments

- `Quaternion` `q`

### Returns `number`

## `Quaternion:rotateTowards(q, step)`

### Arguments

- `Quaternion` `q`

- `number` `step`

### Returns `Quaternion`

## `Quaternion:identity()`

## `Quaternion:invert()`

Inverts this quaternion.

### Returns `Quaternion`

## `Quaternion:conjugate()`

Inverts this quaternion.

### Returns `Quaternion`

## `Quaternion:dot(quat)`

Returns the dot product of this quaternion and another

### Arguments

- `Quaternion` `quat`

### Returns `number`

## `Quaternion:lengthSq()`

Returns the length squared of this quaternion.

### Returns `number`

## `Quaternion:length()`

Returns the length of this quaternion.

### Returns `number`

## `Quaternion:normalize()`

Normalizes this quaternion.

### Returns `Quaternion`

## `Quaternion:multiply(q)`

Multiplies this quaternion with another

### Arguments

- `Quaternion` `q`

### Returns `Quaternion`

## `Quaternion:premultiply(q)`

Multiplies this quaternion with another

### Arguments

- `Quaternion` `q`

### Returns `Quaternion`

## `Quaternion:multiplyQuaternions(a, b)`

Multiplies this quaternion with another

### Arguments

- `Quaternion` `a`

- `Quaternion` `b`

### Returns `Quaternion`

## `Quaternion:getMatrix()`

Returns a matrix representation of this quaternion

### Returns `Matrix4`

## `Quaternion:getEular()`

Returns an eular angles representation of this quaternion, in degrees (ZYX order).

### Returns `Vector3`

## `Quaternion:slerp(qb, t)`

Spherical linear interpolation from this to another quaternion.

### Arguments

- `Quaternion` `qb`

- `number` `t`

### Returns `Quaternion`

## `Quaternion:slerpQuaternions(qa, qb, t)`

Spherical linear interpolation between two quaternions.

### Arguments

- `Quaternion` `qa`

- `Quaternion` `qb`

- `number` `t`

### Returns `Quaternion`

## `Quaternion:random()`

Returns a random quaternion

### Returns `Quaternion`

## `Quaternion:equals(q)`

Returns true if the two quaternions are equal.

### Arguments

- `Quaternion` `q`

### Returns `boolean`

## `Quaternion:getVector()`

### Returns `Vector4`
