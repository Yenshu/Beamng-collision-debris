# Copyright (c) 2026 Yenshu
# SPDX-License-Identifier: MPL-2.0

from lupa import LuaRuntime
from lua_test_bootstrap import BASE_LUA_PRELUDE

lua = LuaRuntime(unpack_returned_tuples=True)
lua.execute(BASE_LUA_PRELUDE + '''
currentVehicle=nil
function getObjectByID(id) return currentVehicle end
''')
paint = lua.execute('return require("ge/extensions/yenshu/collision/debris/vehiclePaint")')
if isinstance(paint, tuple):
    paint = paint[0]

fallback = paint.getVehiclePaintColor(123)
assert fallback.r == 0.62 and fallback.g == 0.62 and fallback.b == 0.62

lua.execute('currentVehicle={color={r=1.2,g=0.5,b=-0.2}}')
rgb = paint.getVehiclePaintColor(123)
assert rgb.r == 1.0 and rgb.g == 0.5 and rgb.b == 0.0

lua.execute('currentVehicle={color={x=0.1,y=0.2,z=0.3}}')
xyz = paint.getVehiclePaintColor(123)
assert xyz.r == 0.1 and xyz.g == 0.2 and xyz.b == 0.3

lua.execute('currentVehicle={color={0.4,0.5,0.6}}')
array = paint.getVehiclePaintColor(123)
assert array.r == 0.4 and array.g == 0.5 and array.b == 0.6

lua.execute('currentVehicle={colorPalette0="255 128 0"}')
scaled = paint.getVehiclePaintColor(123)
assert scaled.r == 1.0
assert abs(scaled.g - (128 / 255)) < 0.0001 and scaled.b == 0.0

lua.execute('currentVehicle={color=nil,colorPalette0=nil,colorPalette1={r=0.7,g=0.8,b=0.9}}')
palette = paint.getVehiclePaintColor(123)
assert palette.r == 0.7 and palette.g == 0.8 and palette.b == 0.9

print('VEHICLE_PAINT_PASS')
