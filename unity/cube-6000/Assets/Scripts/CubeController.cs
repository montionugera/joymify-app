using UnityEngine;

namespace Cube
{
    public class CubeController : MonoBehaviour 
    {
        private Renderer _cubeRenderer;
    
        void Start()
        {
            _cubeRenderer = GetComponent<Renderer>();
            // Tell Flutter the scene is loaded
            SendToFlutter.Send("scene_loaded");
        
            _cubeRenderer.material.color = Color.cyan;
        }
    
        // Called from Flutter when buttons are pressed
        public void ChangeColor(string colorName)
        {
            Color newColor = Color.white;
        
            switch(colorName.ToLower())
            {
                case "red": newColor = Color.red; break;
                case "green": newColor = Color.green; break; 
                case "blue": newColor = Color.blue; break;
            }
        
            _cubeRenderer.material.color = newColor;
        
            // Send response back to Flutter
            SendToFlutter.Send($"color_changed_to_{colorName}");
        }
        public void PingPong(string ping)
        {
            SendToFlutter.Send($"pong");
        }
    }
}