import RactiveContextable from "./contextable.js"

RactiveModelTitle = RactiveContextable.extend({

  data: -> {
    isEditing:          undefined # Boolean
    title:              undefined # String
  }

  getContextMenuOptions: (clientX, clientY) ->
    []

  on: {

    'title-context-menu': (context) ->
      if not @get('isEditing')
        @fire('show-context-menu', { component: this, event: context.event })
        return
      @fire('hide-context-menu')
      if context.event.isLongPress
        return
      @fire('edit-title')
      false

    'edit-title': ->

      defaultOnEmpty = (s) -> if s is '' then "Untitled" else s

      if @get('isEditing')
        oldName = @get('title')
        newName = prompt("Enter a new name for your model", oldName)
        title   = defaultOnEmpty(newName) ? oldName
        if title isnt oldName
          @set('title', title)
          @fire('title-changed', title)

      return

  }

  template:
    """
    <div class="netlogo-model-masthead">
      <div class="flex-column netlogo-model-title-wrapper">
        <h2 id="netlogo-title" aria-label="Model Title"
            on-contextmenu="title-context-menu"
            class="netlogo-widget netlogo-model-title {{classes}}{{# isEditing }} interface-unlocked initial-color{{/}}"
            on-click="edit-title">
          {{ title }}
        </h2>
        {{# hasWorkInProgress}}
        <p class="netlogo-model-modified" role="status">Modified from original</p>
        {{/}}
      </div>
    </div>
    """

})

export default RactiveModelTitle
