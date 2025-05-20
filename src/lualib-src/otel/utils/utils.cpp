/* Copyright (c) 2024 Huawei Technologies Co., Ltd.
 * openUBMC is licensed under Mulan PSL v2.
 * You can use this software according to the terms and conditions of the Mulan PSL v2.
 * You may obtain a copy of Mulan PSL v2 at:
 *          http://license.coscl.org.cn/MulanPSL2
 * THIS SOFTWARE IS PROVIDED ON AN "AS IS" BASIS, WITHOUT WARRANTIES OF ANY KIND,
 * EITHER EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO NON-INFRINGEMENT,
 * MERCHANTABILITY OR FIT FOR A PARTICULAR PURPOSE.
 * See the Mulan PSL v2 for more details.
 */
#include "utils.h"
namespace Otel {
namespace Utils {

void get_attributes(lua_State *L, AttributeMap &attributes)
{
    lua_pushnil(L);
    while (lua_next(L, 4) != 0) {
        if (!lua_isstring(L, -2)) {
            luaL_error(L, "Attribute key must be string");
        }
        const char *key = lua_tostring(L, -2);
        size_t len = 0;
        const char *str = nullptr;

        switch (lua_type(L, -1)) {
            case LUA_TBOOLEAN: {
                bool value = static_cast<bool>(lua_toboolean(L, -1));
                attributes.emplace(key, value);
                break;
            }
            case LUA_TNUMBER: {
                if (lua_isinteger(L, -1)) {
                    int64_t value = lua_tointeger(L, -1);
                    attributes.emplace(key, value);
                } else {
                    double value = lua_tonumber(L, -1);
                    attributes.emplace(key, value);
                }
                break;
            }
            case LUA_TSTRING: {
                str = lua_tolstring(L, -1, &len);
                attributes.emplace(key, nostd::string_view(str, len));
                break;
            }
            case LUA_TNIL: {
                attributes.emplace(key, "nil");
                break;
            }
            default: {
                luaL_error(L, "Unsupported type for key: %s", key);
            }
        }
        lua_pop(L, 1);
    }
}
} // namespace Utils
} // namespace Otel