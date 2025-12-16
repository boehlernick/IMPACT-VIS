const { useState } = React;

export default function ToggleSection({ id, label, children, initiallyVisible = true }) {
  const [visible, setVisible] = useState(initiallyVisible);
  const [hovered, setHovered] = useState(false);

  return (
    <div id={id}>
      <div
        role="button"
        tabIndex={0}
        onClick={() => setVisible(!visible)}
        onKeyPress={(e) => {
          if (e.key === "Enter" || e.key === " ") setVisible(!visible);
        }}
        onMouseEnter={() => setHovered(true)}
        onMouseLeave={() => setHovered(false)}
        style={{
          width: "100%",
          cursor: "pointer",
          fontWeight: "800",
          color: "#0078D4",
          backgroundColor: hovered ? "#f3f2f1" : "transparent",
          padding: "4px 0px", 
          borderRadius: "0px",
          transition: "background-color 0.2s ease",
        }}
      >
        {label}
      </div>

      {/* Always render children, just hide them visually */}
      <div style={{ display: visible ? "block" : "none" }}>
        {children}
      </div>
    </div>
  );
}