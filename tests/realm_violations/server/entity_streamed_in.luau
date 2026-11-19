--!strict

Events.EntityStreamedIn:connect(function(entity)
    print(entity.id)
end)
