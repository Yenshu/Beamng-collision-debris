// Copyright (c) 2026 Yenshu
// SPDX-License-Identifier: MPL-2.0

angular.module('beamng.apps')
.directive('collisionDebrisScenario', [function () {
  return {
    template:
      '<div class="cd-scenario" style="width:100%;height:100%;box-sizing:border-box;padding:8px 10px;background:rgba(10,12,16,0.72);color:#eef1f4;border-radius:4px;font-family:inherit;font-size:13px;line-height:1.25;">' +
        '<div style="font-size:11px;opacity:.72;letter-spacing:.07em;margin-bottom:6px;">COLLISION TEST</div>' +
        '<div style="display:flex;gap:5px;margin-bottom:6px;">' +
          '<button ng-click="stage(\'frontal\')" ng-class="{active:scenario===\'frontal\'}" style="flex:1;min-width:0;padding:5px 4px;border:1px solid rgba(255,255,255,.18);border-radius:3px;background:rgba(255,255,255,.08);color:#eef1f4;cursor:pointer;">Frontal</button>' +
          '<button ng-click="stage(\'tbone\')" ng-class="{active:scenario===\'tbone\'}" style="flex:1;min-width:0;padding:5px 4px;border:1px solid rgba(255,255,255,.18);border-radius:3px;background:rgba(255,255,255,.08);color:#eef1f4;cursor:pointer;">T-bone</button>' +
        '</div>' +
        '<button ng-click="start()" style="width:100%;padding:7px 5px;border:0;border-radius:3px;background:#e8751a;color:#111;font-weight:700;cursor:pointer;">Start crash</button>' +
        '<button ng-click="restage()" style="width:100%;margin-top:5px;padding:5px;border:1px solid rgba(255,255,255,.16);border-radius:3px;background:rgba(255,255,255,.06);color:#eef1f4;cursor:pointer;">Reset positions</button>' +
        '<div style="margin-top:6px;font-size:11px;opacity:.82;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">{{ status }}</div>' +
        '<style>' +
          '.cd-scenario button.active{background:#e8751a!important;border-color:#e8751a!important;color:#111!important;font-weight:700}' +
          '.cd-scenario button:hover{filter:brightness(1.16)}' +
        '</style>' +
      '</div>',
    replace: true,
    link: function (scope) {
      'use strict'
      scope.scenario = 'frontal'
      scope.status = 'Loading collision test controls'

      scope.stage = function (key) {
        scope.scenario = key
        bngApi.engineLua('if mainLevel and mainLevel.stageCollisionScenario then mainLevel.stageCollisionScenario(\'' + key + '\') end')
      }
      scope.start = function () {
        bngApi.engineLua('if mainLevel and mainLevel.startCollisionTest then mainLevel.startCollisionTest() end')
      }
      scope.restage = function () {
        scope.stage(scope.scenario)
      }

      var phaseText = {
        waitingForMission: 'Waiting for the level',
        staged: 'Staged — press Start crash',
        driving: 'Crash running',
        braking: 'Braking after contact',
        complete: 'Complete — reset positions to run again',
        failed: 'Scenario failed; see the BeamNG log',
        idle: 'Choose a scenario'
      }
      var busy = false
      var poll = function () {
        if (busy) return
        busy = true
        bngApi.engineLua('(function() if mainLevel and mainLevel.getCollisionTestState then return mainLevel.getCollisionTestState() end end)()', function (r) {
          busy = false
          scope.$evalAsync(function () {
            if (!r) {
              scope.status = 'Load the Collision Debris Test map'
              return
            }
            scope.scenario = r.scenario || scope.scenario
            scope.status = (r.scenarioLabel || 'Scenario') + ': ' + (phaseText[r.phase] || r.phase || 'Ready')
          })
        })
      }
      var timer = setInterval(poll, 500)
      poll()
      scope.$on('$destroy', function () { clearInterval(timer) })
    }
  }
}]);
