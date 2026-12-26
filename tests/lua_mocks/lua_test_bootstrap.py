# Copyright (c) 2026 Yenshu
# SPDX-License-Identifier: MPL-2.0

"""Shared Lua bootstrap for lightweight BeamNG mock tests."""

BASE_LUA_PRELUDE = r"""
package.path='lua/?.lua;'..package.path
math.atan2 = math.atan2 or math.atan
local vecmt={}
vecmt.__index=vecmt
function vec3(x,y,z) return setmetatable({x=x or 0,y=y or 0,z=z or 0},vecmt) end
function vecmt.__add(a,b) return vec3(a.x+b.x,a.y+b.y,a.z+b.z) end
function vecmt.__sub(a,b) return vec3(a.x-b.x,a.y-b.y,a.z-b.z) end
function vecmt.__unm(a) return vec3(-a.x,-a.y,-a.z) end
function vecmt.__mul(a,b)
 if type(a)=='number' then return vec3(a*b.x,a*b.y,a*b.z) end
 if type(b)=='number' then return vec3(a.x*b,a.y*b,a.z*b) end
 return vec3(a.x*b.x,a.y*b.y,a.z*b.z)
end
function vecmt:length() return math.sqrt(self.x*self.x+self.y*self.y+self.z*self.z) end
function vecmt:normalize() local l=self:length(); if l>0 then self.x=self.x/l; self.y=self.y/l; self.z=self.z/l end; return self end
function vecmt:normalized() local l=self:length(); if l>0 then return vec3(self.x/l,self.y/l,self.z/l) end; return vec3(0,0,1) end
function vecmt:dot(o) return self.x*o.x+self.y*o.y+self.z*o.z end
function vecmt:cross(o) return vec3(self.y*o.z-self.z*o.y,self.z*o.x-self.x*o.z,self.x*o.y-self.y*o.x) end
function vecmt:set(x,y,z) self.x=x;self.y=y;self.z=z end
function vecmt:setScaled(a) self.x=self.x*a;self.y=self.y*a;self.z=self.z*a end
"""
