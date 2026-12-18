--[[______   __
  / ____/ | / /  by: GNanimates / https://gnon.top / Discord: @gn68s
 / / __/  |/ / name: Quaterion library
/ /_/ / /|  /  desc: 
\____/_/ |_/ source: link ]]
local epsilon = 2.22044604925031308e-16

---@class Quaternion
---@field x number
---@field y number
---@field z number
---@field w number
local Quaternion = {}
Quaternion.__index = Quaternion

Quaternion.__sub = function (lhs, rhs)
	return Quaternion.new(lhs.x-rhs.x, lhs.y-rhs.y, lhs.z-rhs.z, lhs.w-rhs.w)
end

Quaternion.__add = function (lhs, rhs)
	return Quaternion.new(lhs.x+rhs.x, lhs.y+rhs.y, lhs.z+rhs.z, lhs.w+rhs.w)
end

Quaternion.__mul = function (lhs, rhs)
	return Quaternion.new(
		lhs.w*rhs.x + lhs.x*rhs.w + lhs.y*rhs.z - lhs.z*rhs.y,
		lhs.w*rhs.y + lhs.y*rhs.w + lhs.z*rhs.x - lhs.x*rhs.z,
		lhs.w*rhs.z + lhs.z*rhs.w + lhs.x*rhs.y - lhs.y*rhs.x,
		lhs.w*rhs.w - lhs.x*rhs.x - lhs.y*rhs.y - lhs.z*rhs.z
	)
end

Quaternion.__div = function (lhs, rhs)
	if type(rhs) == "number" then
		return Quaternion.new(
			lhs.x / rhs,
			lhs.y / rhs,
			lhs.z / rhs,
			lhs.w / rhs
		)
	end
	return lhs * rhs:clone():invert()
end

---@operator unm: Quaternion
Quaternion.__unm = function (lhs)
	return Quaternion.new(-lhs.x, -lhs.y, -lhs.z, -lhs.w)
end

---@private
Quaternion.__eq = function (lhs, rhs)
	return lhs:equals(rhs)
end

---@private
Quaternion.__tostring = function (lhs)
	return string.format("(%f,%f,%f,%f)",lhs.x,lhs.y,lhs.z,lhs.w)
end
---@operator len: number
Quaternion.__len = function (lhs)
	return lhs:length()
end
---@operator call: Quaternion
Quaternion.__call = function (lhs, x,y,z,w)
	return Quaternion.new(x,y,z,w)
end

---@overload fun():Quaternion
---@overload fun(vec4: Vector4):Quaternion
---@overload fun(tbl:integer[]):Quaternion
---@overload fun(tbl:{x:number,y:number,z:number,w:number}):Quaternion
---@param x number
---@param y number
---@param z number
---@param w number
---@return Quaternion
function Quaternion.new(x,y,z,w)
	local xt,yt,zt,wt = type(x), type(y), type(z), type(w)
	local new = {}
	setmetatable(new,Quaternion)
	if (xt == "number" and yt == "number" and zt == "number" and wt == "number") then
		new.x = x
		new.y = y
		new.z = z
		new.w = w or 1
	elseif xt == "Vector4" and yt == "nil" and zt == "nil" and wt == "nil" then
		new.x = x.x
		new.y = x.y
		new.z = x.z
		new.w = x.w
	elseif xt == "table" then
		if x.x then
			new.x = x.x
			new.y = x.y
			new.z = x.z
			new.w = x.w
		else
			new.x = x[1]
			new.y = x[2]
			new.z = x[3]
			new.w = x[4]
		end
	else
		new.x = 0
		new.y = 0
		new.z = 0
		new.w = 1
	end
	return new
end


---@param x number
---@param y number
---@param z number
---@param w number
---@return Quaternion
function Quaternion:set(x,y,z,w)
	self.x = x
	self.y = y
	self.z = z
	self.w = w
	return self
end

---@return Quaternion
function Quaternion:clone()
	return Quaternion.new(self.x,self.y,self.z,self.w)
end

---@param quat Quaternion
---@return Quaternion
function Quaternion:copy(quat)
	self.x = quat.x
	self.y = quat.y
	self.z = quat.z
	self.w = quat.w
	return self
end

---Sets the Quaternion from euler angles, in degrees (ZYX order)
---@param eular Vector3
---@return Quaternion
function Quaternion:setFromEular(eular)
	local x,y,z = math.rad(eular.x),math.rad(eular.y),math.rad(eular.z)
	local cos,sin = math.cos,math.sin

	local c1,c2,c3 = cos(x/2),cos(y/2),cos(z/2)
	local s1,s2,s3 = sin(x/2),sin(y/2),sin(z/2)
	-- order is ZYX (q = qz * qy * qx)
	self.x = s1 * c2 * c3 - c1 * s2 * s3
	self.y = c1 * s2 * c3 + s1 * c2 * s3
	self.z = c1 * c2 * s3 - s1 * s2 * c3
	self.w = c1 * c2 * c3 + s1 * s2 * s3
	return self
end

---@param axis Vector3
---@param angle number
---@return Quaternion
function Quaternion:setFromAxisAngle(axis, angle)
	local half_angle = angle / 2
	local s = math.sin(half_angle)
	self.x = axis.x * s
	self.y = axis.y * s
	self.z = axis.z * s
	self.w = math.cos(half_angle)
	return self
end


---Sets the Quaternion from the rotation component of a matrix
---@param matrix Matrix4
---@return Quaternion
function Quaternion:setFromMatrix(matrix)
	local m11, m12, m13 = matrix.v11, matrix.v12, matrix.v13
	local m21, m22, m23 = matrix.v21, matrix.v22, matrix.v23
	local m31, m32, m33 = matrix.v31, matrix.v32, matrix.v33

	local sx = math.sqrt(m11 * m11 + m21 * m21 + m31 * m31)
	local sy = math.sqrt(m12 * m12 + m22 * m22 + m32 * m32)
	local sz = math.sqrt(m13 * m13 + m23 * m23 + m33 * m33)
	if sx > 0 then m11, m21, m31 = m11 / sx, m21 / sx, m31 / sx end
	if sy > 0 then m12, m22, m32 = m12 / sy, m22 / sy, m32 / sy end
	if sz > 0 then m13, m23, m33 = m13 / sz, m23 / sz, m33 / sz end

	local trace = m11 + m22 + m33
	if trace > 0 then
		local s = math.sqrt(trace + 1.0) * 2
		self.w = 0.25 * s
		self.x = (m32 - m23) / s
		self.y = (m13 - m31) / s
		self.z = (m21 - m12) / s
	elseif m11 > m22 and m11 > m33 then
		local s = math.sqrt(1.0 + m11 - m22 - m33) * 2
		self.w = (m32 - m23) / s
		self.x = 0.25 * s
		self.y = (m12 + m21) / s
		self.z = (m13 + m31) / s
	elseif m22 > m33 then
		local s = math.sqrt(1.0 + m22 - m11 - m33) * 2
		self.w = (m13 - m31) / s
		self.x = (m12 + m21) / s
		self.y = 0.25 * s
		self.z = (m23 + m32) / s
	else
		local s = math.sqrt(1.0 + m33 - m11 - m22) * 2
		self.w = (m21 - m12) / s
		self.x = (m13 + m31) / s
		self.y = (m23 + m32) / s
		self.z = 0.25 * s
	end
	return self:normalize()
end

---@param vfrom Vector3
---@param vto Vector3
---@return Quaternion
function Quaternion:setFromUnitVectors(vfrom, vto)
	local r = vfrom:dot(vto) + 1
	if r < epsilon then
		r = 0
		if math.abs(vfrom.x) > math.abs(vfrom.z) then
			self.x = -vfrom.y
			self.y = vfrom.x
			self.z = 0
			self.w = r
		else
			self.x = 0
			self.y = -vfrom.z
			self.z = vfrom.y
			self.w = r
		end
	else
		self.x = vfrom.y * vto.z - vfrom.z * vto.y
		self.y = vfrom.z * vto.x - vfrom.x * vto.z
		self.z = vfrom.x * vto.y - vfrom.y * vto.x
		self.w = r
	end
	return self:normalize()
end

---@param q Quaternion
---@return number
function Quaternion:angleTo(q)
	return 2 * math.acos(math.abs(math.clamp(self:dot(q), -1, 1)))
end

---@param q Quaternion
---@param step number
---@return Quaternion
function Quaternion:rotateTowards(q,step)
	local angle = self:angleTo(q)
	if angle == 0 then return self end
	local t = math.min(1, step / angle)
	return self:slerp(q, t)
end

function Quaternion:identity()
	self.x = 0
	self.y = 0
	self.z = 0
	self.w = 1
	return self
end

--- Inverts this quaternion.
---@return Quaternion
function Quaternion:invert()
	local lenSq = self:lengthSq()
	if lenSq == 0 then
		return self:identity()
	end
	self.x = -self.x / lenSq
	self.y = -self.y / lenSq
	self.z = -self.z / lenSq
	self.w = self.w / lenSq
	return self
end

--- Inverts this quaternion.
---@return Quaternion
function Quaternion:conjugate()
	self.x = -self.x
	self.y = -self.y
	self.z = -self.z
	return self
end

---Returns the dot product of this quaternion and another
---@param quat Quaternion
---@return number
function Quaternion:dot(quat)
	return self.x * quat.x + self.y * quat.y + self.z * quat.z + self.w * quat.w
end

---Returns the length squared of this quaternion.
---@return number
function Quaternion:lengthSq()
	return self.x * self.x + self.y * self.y + self.z * self.z + self.w * self.w
end

---Returns the length of this quaternion.
---@return number
function Quaternion:length()
	return math.sqrt(self:lengthSq())
end

--- Normalizes this quaternion.
---@return Quaternion
function Quaternion:normalize()
	local len = self:length()
	if len > 0 then
		self.x = self.x / len
		self.y = self.y / len
		self.z = self.z / len
		self.w = self.w / len
	else
		self.x = 0
		self.y = 0
		self.z = 0
		self.w = 1
	end
	return self
end

---Multiplies this quaternion with another
---@param q Quaternion
---@return Quaternion
function Quaternion:multiply(q)
	return self:multiplyQuaternions(self,q)
end

---Multiplies this quaternion with another
---@param q Quaternion
---@return Quaternion
function Quaternion:premultiply(q)
	return self:multiplyQuaternions(q,self)
end

---Multiplies this quaternion with another
---@param a Quaternion
---@param b Quaternion
---@return Quaternion
function Quaternion:multiplyQuaternions(a,b)
	local qax, qay, qaz, qaw = a.x, a.y, a.z, a.w
	local qbx, qby, qbz, qbw = b.x, b.y, b.z, b.w
	
	self.x = qax * qbw + qaw * qbx + qay * qbz - qaz * qby
	self.y = qay * qbw + qaw * qby + qaz * qbx - qax * qbz
	self.z = qaz * qbw + qaw * qbz + qax * qby - qay * qbx
	self.w = qaw * qbw - qax * qbx - qay * qby - qaz * qbz
	return self
end

---Returns a matrix representation of this quaternion
---@return Matrix4
function Quaternion:getMatrix()
	local mat = matrices.mat4()
	local x,y,z,w = self.x,self.y,self.z,self.w
	local len = math.sqrt(x*x + y*y + z*z + w*w)
	if len > 0 then
		x, y, z, w = x / len, y / len, z / len, w / len
	else
		x, y, z, w = 0, 0, 0, 1
	end
	local x2,y2,z2 = x+x, y+y, z+z
	local xx, xy, xz = x*x2, x*y2, x*z2
	local yy, yz, zz = y*y2, y*z2, z*z2
	local wx, wy, wz = w*x2, w*y2, w*z2

	mat.v11 = 1 - (yy+zz)
	mat.v21 = xy + wz
	mat.v31 = xz - wy
	mat.v41 = 0
	
	mat.v12 = xy - wz
	mat.v22 = 1 - (xx+zz)
	mat.v32 = yz + wx
	mat.v42 = 0
	
	mat.v13 = xz + wy
	mat.v23 = yz - wx
	mat.v33 = 1 - (xx+yy)
	mat.v43 = 0
	
	mat.v14 = 0
	mat.v24 = 0
	mat.v34 = 0
	mat.v44 = 1
	return mat
end

---Returns an eular angles representation of this quaternion, in degrees (ZYX order).
---@return Vector3
function Quaternion:getEular()
	local mat = self:getMatrix()

	local y = math.asin(math.clamp(-mat.v31, -1, 1))
	local x, z
	if math.abs(mat.v31) < 0.9999999 then
		x = math.atan2(mat.v32, mat.v33)
		z = math.atan2(mat.v21, mat.v11)
	else
		z = 0
		if mat.v31 < 0 then
			x = math.atan2(mat.v12, mat.v22)
		else
			x = math.atan2(-mat.v12, mat.v22)
		end
	end

	return vectors.vec3(math.deg(x), math.deg(y), math.deg(z))
end

---Spherical linear interpolation from this to another quaternion.
---@param qb Quaternion
---@param t number
---@return Quaternion
function Quaternion:slerp(qb, t)
	if t == 0 then return self end
	if t == 1 then return self:copy(qb) end

	local x = self.x
	local y = self.y
	local z = self.z
	local w = self.w
	local cos_half_theta = w * qb.w + x * qb.x + y * qb.y + z * qb.z
	if (cos_half_theta < 0) then
		self.w = -qb.w
		self.x = -qb.x
		self.y = -qb.y
		self.z = -qb.z
		cos_half_theta = -cos_half_theta
	else
		self:copy(qb)
	end
	if (cos_half_theta >= 1.0) then
		self.w = w
		self.x = x
		self.y = y
		self.z = z
		return self
	end

	local sqr_sin_half_theta = 1.0 - cos_half_theta * cos_half_theta
	if (sqr_sin_half_theta <= epsilon) then
		local s = 1 - t
		self.w = s * w + t * self.w
		self.x = s * x + t * self.x
		self.y = s * y + t * self.y
		self.z = s * z + t * self.z
		return self:normalize()
	end
	
	local sin_half_theta = math.sqrt(sqr_sin_half_theta)
	local half_theta = math.atan2(sin_half_theta, cos_half_theta)
	local ratio_a = math.sin((1 - t) * half_theta) / sin_half_theta
	local ratio_b = math.sin(t * half_theta) / sin_half_theta
	
	self.w = (w * ratio_a + self.w * ratio_b)
	self.x = (x * ratio_a + self.x * ratio_b)
	self.y = (y * ratio_a + self.y * ratio_b)
	self.z = (z * ratio_a + self.z * ratio_b)
	return self
end

---Spherical linear interpolation between two quaternions.
---@param qa Quaternion
---@param qb Quaternion
---@param t number
---@return Quaternion
function Quaternion:slerpQuaternions(qa,qb,t)
	return self:copy(qa):slerp(qb,t)
end

---Returns a random quaternion
---@return Quaternion
function Quaternion:random()
	local theta1 = 2 * math.pi * math.random()
	local theta2 = 2 * math.pi * math.random()

	local x0 = math.random()
	local r1 = math.sqrt(1 - x0)
	local r2 = math.sqrt(x0)

	self:set(
		r1 * math.sin(theta1),
		r1 * math.cos(theta1),
		r2 * math.sin(theta2),
		r2 * math.cos(theta2)
	)
	return self
end

---Returns true if the two quaternions are equal.
---@param q Quaternion
---@return boolean
function Quaternion:equals(q)
	return self.x == q.x
		and self.y == q.y
		and self.z == q.z
		and self.w == q.w
end

---@return Vector4
function Quaternion:getVector()
	return vec(self.x,self.y,self.z,self.w)
end

return Quaternion